import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var editor: EditorSession
    @Environment(\.undoManager) private var undo
    @Environment(\.openDocument) private var openDocument

    init(document: MapDocument) {
        _editor = State(initialValue: EditorSession(document: document))
    }

    var body: some View {
        @Bindable var editor = editor
        NavigationSplitView(columnVisibility: $editor.columns) {
            MapOutline(editor: editor)
                .navigationSplitViewColumnWidth(min: 175, ideal: 245, max: 410)
        } detail: {
            CanvasBridge(editor: editor)
                .onGeometryChange(for: CGSize.self, of: \.size) { size in editor.resize(size) }
                .frame(minWidth: 360, maxWidth: .infinity, minHeight: 260, maxHeight: .infinity)
                .overlay(alignment: .bottom) { CanvasAccessories(editor: editor) }
                .overlay(alignment: .bottomTrailing) {
                    if !editor.overviewFrame.isNull {
                        MapOverview(editor: editor).padding(.trailing, 16).padding(.bottom, 60)
                    }
                }
                .overlay(alignment: .topLeading) {
                    if editor.focusID != nil {
                        Button("Show Entire Map", systemImage: "arrow.up.left.and.arrow.down.right") {
                            editor.showMap()
                        }
                        .accessibilityIdentifier("leave-focus")
                        .buttonStyle(.borderless)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 13)
                        .frame(height: 32)
                        .background(.regularMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(.quaternary))
                        .padding(14)
                        .disabled(editor.draft != nil)
                    }
                }
                .overlay {
                    if editor.dropTarget {
                        RoundedRectangle(cornerRadius: 16).strokeBorder(.tint, lineWidth: 3).padding(6)
                    }
                }
                .dropDestination(for: URL.self) { items, _ in
                    guard let url = items.first, url.isFileURL else { return false }
                    Task { await open(url) }
                    return true
                } isTargeted: {
                    editor.dropTarget = $0
                }
                .inspector(isPresented: $editor.inspector) {
                    Group {
                        if let object = editor.annotation {
                            AnnotationInspector(editor: editor).id(object)
                        } else {
                            IdeaInspector(editor: editor)
                        }
                    }
                    .inspectorColumnWidth(min: 240, ideal: 275, max: 420)
                }
                .toolbar(id: "map-editor") { EditorTools(editor: editor) }
        }
        .frame(minWidth: 650, minHeight: 425)
        .focusedSceneValue(editor)
        .onChange(of: undo, initial: true) { _, manager in editor.undo = manager }
        .onChange(of: editor.document.revision, initial: true) { _, _ in editor.synchronize() }
        .alert(
            "Couldn’t complete the change",
            isPresented: Binding(
                get: { editor.issue != nil }, set: { if !$0 { editor.issue = nil } }
            )
        ) {
            Button("OK", role: .cancel) { editor.issue = nil }
        } message: {
            Text(editor.issue ?? "")
        }
    }

    private func open(_ url: URL) async {
        let grant = url.startAccessingSecurityScopedResource()
        defer { if grant { url.stopAccessingSecurityScopedResource() } }
        do { try await openDocument(at: url) } catch is CancellationError {} catch {
            editor.issue = error.localizedDescription
        }
    }
}

private struct EditorTools: CustomizableToolbarContent {
    @Bindable var editor: EditorSession
    var body: some CustomizableToolbarContent {
        ToolbarItem(id: "branch", placement: .primaryAction) {
            Button("Add Branch", systemImage: "plus") { editor.insert() }
                .help("Add a child branch (Tab)")
                .accessibilityIdentifier("add-branch")
                .disabled(!editor.canStructure)
        }
        ToolbarItem(id: "box", placement: .primaryAction) {
            Button("Add Box", systemImage: "plus.rectangle") { editor.insert(kind: .box) }
                .help("Add a box (Option-Tab)")
                .disabled(!editor.canStructure)
        }
        ToolbarItem(id: "drawing", placement: .primaryAction) {
            Menu {
                DrawingMenu(editor: editor)
            } label: {
                Label(
                    "Drawing Tools", systemImage: editor.tool == .select ? "scribble.variable" : editor.tool.symbol
                )
            }
            .accessibilityIdentifier("drawing-tools")
            .help("Choose a drawing tool or edit an annotation")
            .disabled(editor.draft != nil)
        }
        ToolbarItem(id: "edit", placement: .primaryAction) {
            Button("Edit Idea", systemImage: "pencil") { editor.rename() }
                .help("Edit the selected idea (Space)")
                .disabled(!editor.hasSelection || editor.draft != nil)
        }
        ToolbarItem(id: "fold", placement: .primaryAction) {
            Button(
                editor.current?.collapsed == true ? "Expand" : "Collapse",
                systemImage: editor.current?.collapsed == true
                    ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left"
            ) {
                editor.fold()
            }
            .disabled(!editor.canFold)
        }.defaultCustomization(.hidden)
        ToolbarItem(id: "fit", placement: .primaryAction) {
            Button("Zoom to Fit", systemImage: "arrow.up.left.and.down.right.magnifyingglass") { editor.fit() }
        }.defaultCustomization(.hidden)
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(id: "inspector", placement: .primaryAction) {
            Button("Inspector", systemImage: "sidebar.right") { editor.inspector.toggle() }
                .help("Show or hide the inspector")
                .accessibilityIdentifier("show-inspector")
        }
    }
}

private struct CanvasAccessories: View {
    let editor: EditorSession
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                if editor.tool != .select {
                    HStack(spacing: 8) {
                        Label(editor.tool.hint, systemImage: editor.tool.symbol)
                        Button("Done") { editor.useTool(.select) }
                            .buttonStyle(.borderless).fontWeight(.medium)
                    }.font(.callout).padding(.horizontal, 14).frame(height: 32)
                        .background(.regularMaterial, in: Capsule()).fixedSize()
                } else if editor.displayFile.map.ideas.count == 1 {
                    HStack(spacing: 7) {
                        Image(systemName: "keyboard")
                        Text("Space to edit · Tab to add a branch")
                    }
                    .font(.callout)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(.regularMaterial, in: Capsule())
                    .fixedSize()
                }
                Spacer(minLength: 14)
                controls
            }
            controls
        }
        .padding(16)
    }

    private var controls: some View {
        HStack(spacing: 2) {
            Button("Zoom Out", systemImage: "minus") { editor.zoom(1 / 1.2) }
                .help("Zoom out")
            Menu {
                Button("Zoom to Fit") { editor.fit() }
                Divider()
                ForEach([25, 50, 75, 100, 125, 150, 200, 400], id: \.self) { percent in
                    Button("\(percent)%") { editor.zoom(CGFloat(percent) / (100 * editor.camera.scale)) }
                }
            } label: {
                Text(Double(editor.camera.scale).formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit()
                    .frame(minWidth: 48)
            }
            .accessibilityLabel("Zoom level")
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            Button("Zoom In", systemImage: "plus") { editor.zoom(1.2) }.help("Zoom in")
            Divider().frame(height: 14).padding(.horizontal, 4)
            Button("Zoom to Fit", systemImage: "viewfinder") { editor.fit() }
                .help("Fit the entire map")
                .accessibilityIdentifier("fit-map")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .controlSize(.regular)
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.quaternary))
        .fixedSize()
    }
}
