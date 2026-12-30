import MindaCore
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct SpatialSurface: View {
    let editor: EditorSession
    @Bindable var pane: SpatialPane
    @State private var width: CGFloat = 0
    var body: some View {
        VStack(spacing: 0) {
            if let error = pane.error {
                ContentUnavailableView("Can’t Draw 3D Map", systemImage: "cube", description: Text(error))
            } else {
                SpatialBridge(editor: editor)
                    .onGeometryChange(for: CGSize.self, of: \.size) { value in
                        pane.resize(value); width = value.width
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .dropDestination(for: URL.self) { items, point in
                        guard let url = items.first, url.isFileURL,
                            UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true,
                            let id = pane.surface?.projection?.hit(point)
                        else { return false }
                        activate()
                        Task { await editor.addImage(url, as: .attached(id)) }
                        return true
                    }
                Divider()
                controls
            }
        }
        .sheet(isPresented: $pane.library, onDismiss: { pane.takeFocus() }) {
            ObjectChooser(editor: editor)
        }
    }
    private func activate() { editor.activate(.spatial); pane.takeFocus() }
    private var controls: some View {
        HStack(spacing: 10) {
            Menu {
                SpatialOptions(editor: editor)
            } label: {
                Label("3D Options", systemImage: "slider.horizontal.3")
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("3D Map options")
            if editor.focusID != nil {
                Button("Show Everything", systemImage: "arrow.uturn.backward") {
                    activate(); editor.showMap(); pane.fit()
                }.help("Leave focus")
            }
            if pane.scene?.surface == nil {
                Label("Reduced graphics", systemImage: "cube.transparent").help(
                    "Reduced graphics. Object shapes need Metal.")
            }
            if width >= 480 {
                Group {
                    Divider()
                    Button("Orbit Left", systemImage: "arrow.left") {
                        activate(); pane.turn(-15, 0)
                    }.help("Orbit left (Option–Left)")
                    Button("Orbit Right", systemImage: "arrow.right") {
                        activate(); pane.turn(15, 0)
                    }.help("Orbit right (Option–Right)")
                    Button("Look Down", systemImage: "arrow.up") {
                        activate(); pane.turn(0, 15)
                    }.help("Raise the camera (Option–Up)")
                    Button("Look Up", systemImage: "arrow.down") {
                        activate(); pane.turn(0, -15)
                    }.help("Lower the camera (Option–Down)")
                    Button("Reset Camera", systemImage: "arrow.counterclockwise") {
                        activate(); pane.reset()
                    }.help("Reset camera (Home)")
                }
            }
            Spacer(minLength: 1)
            if width >= 740 {
                Text("Drag to orbit · Option-drag to pan").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 1)
            }
            if width >= 295 {
                Button("Fit Selection", systemImage: "scope") {
                    activate(); pane.fit(on: Set(editor.selection))
                }
                .disabled(!editor.ready).help("Frame the selected ideas")
                Button(
                    pane.locked ? "Unlock Zoom" : "Lock Zoom", systemImage: pane.locked ? "lock.fill" : "lock.open"
                ) {
                    activate(); editor.spaceOptions("Lock Zoom") { $0.zoomLocked.toggle() }
                }.help(pane.locked ? "Enable zoom gestures" : "Lock zoom gestures")
                Divider()
            }
            Button("Zoom Out", systemImage: "minus") {
                activate(); pane.zoom(1 / 1.2)
            }.help("Zoom out").disabled(pane.locked)
            Text(Double(pane.scale).formatted(.percent.precision(.fractionLength(0))))
                .monospacedDigit().frame(minWidth: 42).lineLimit(1).accessibilityLabel("Zoom").accessibilityValue(
                    Text(pane.scale, format: .percent))
            Button("Zoom In", systemImage: "plus") {
                activate(); pane.zoom(1.2)
            }.help("Zoom in").disabled(pane.locked)
            Button("Zoom to Fit", systemImage: "viewfinder") {
                activate(); pane.fit()
            }.help("Fit this map")
                .accessibilityIdentifier("fit-space")
        }
        .buttonStyle(.borderless).labelStyle(.iconOnly)
        .padding(.horizontal, 12).frame(height: 32).background(.bar)
        .disabled(editor.draft != nil)
    }
}

struct SpatialOptions: View {
    @Bindable private var preferences = Preferences.shared
    let editor: EditorSession
    private var pane: SpatialPane { editor.space }
    private var settings: SpatialSettings { editor.displayFile.map.space }
    private func activate() { editor.activate(.spatial); pane.takeFocus() }
    private func option<T>(_ path: WritableKeyPath<SpatialSettings, T>, _ name: String) -> Binding<T> {
        Binding(
            get: { settings[keyPath: path] },
            set: { value in
                activate(); editor.spaceOptions(name) { $0[keyPath: path] = value }
            })
    }
    var body: some View {
        Button("Choose 3D Object…", systemImage: "cube") {
            activate(); pane.library = true
        }.disabled(!editor.ready)
        Button("Remove Object") {
            activate(); editor.chooseObject(nil)
        }.disabled(!editor.ready)
        Divider()
        Menu("Sky") {
            Picker("Sky", selection: option(\.sky, "Sky")) {
                ForEach(SkyTheme.allCases, id: \.self) { sky in Text(sky.rawValue.capitalized).tag(sky) }
            }.labelsHidden().pickerStyle(.inline)
        }
        Menu("Labels") {
            Picker("Labels", selection: option(\.labels, "Labels")) {
                ForEach(SpatialLabels.allCases, id: \.self) { choice in Text(choice.title).tag(choice) }
            }.labelsHidden().pickerStyle(.inline)
        }
        Toggle("Show 3D Objects", isOn: option(\.showObjects, "Show Objects"))
        Toggle("Show Pictures", isOn: option(\.showImages, "Show Pictures"))
        Toggle("Show Relationships", isOn: option(\.showLinks, "Show Relationships"))
        Divider()
        Section("On This Mac") {
            Toggle("Smooth Edges", isOn: $preferences.smoothEdges)
                .help("Use multisampling when graphics resources allow.")
            Toggle("Translucent Labels", isOn: $preferences.translucentLabels)
                .help("Increase Contrast or Reduce Transparency keeps labels solid.")
        }
        Divider()
        Toggle("Lock Zoom", isOn: option(\.zoomLocked, "Lock Zoom"))
        Button("Fit Selection", systemImage: "scope") {
            activate(); pane.fit(on: Set(editor.selection))
        }.disabled(!editor.ready)
        Button("Zoom to Fit", systemImage: "viewfinder") {
            activate(); pane.fit()
        }
        Button("Reset Camera", systemImage: "arrow.counterclockwise") {
            activate(); pane.reset()
        }
        Menu("Opening View") {
            Button("Save Current Viewpoint") {
                activate(); editor.saveOrbit()
            }
            Button("Return to Saved Viewpoint") {
                activate(); pane.restore()
            }.disabled(settings.saved == nil)
            Button("Clear Saved Viewpoint") {
                activate(); editor.saveOrbit(clear: true)
            }.disabled(settings.saved == nil)
        }
        Divider()
        Button("Focus on Selection") {
            activate(); editor.focusSelection(); pane.fit()
        }.disabled(!editor.ready)
        Button("Show Everything") {
            activate(); editor.showMap(); pane.fit()
        }.disabled(editor.focusID == nil)
        Button("Reset 3D Placement") {
            activate(); editor.clearPose()
        }.disabled(!editor.ready)
    }
}
