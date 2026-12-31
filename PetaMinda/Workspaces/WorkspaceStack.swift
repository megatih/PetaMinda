import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceStack<MapSurface: View>: View {
    let editor: EditorSession
    @ViewBuilder let mapSurface: () -> MapSurface

    var body: some View {
        let spaces = editor.spaces
        if let second = spaces.second {
            if spaces.axis == .beside {
                HSplitView {
                    pane(spaces.first, neighbor: second)
                    pane(second, neighbor: spaces.first)
                }
            } else {
                VSplitView {
                    pane(spaces.first, neighbor: second)
                    pane(second, neighbor: spaces.first)
                }
            }
        } else {
            surface(spaces.first)
        }
    }

    private func pane(_ mode: Workspace, neighbor: Workspace) -> some View {
        let active = mode == editor.spaces.active
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                WorkspacePicker(editor: editor, mode: mode, splitActions: false)
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .foregroundStyle(active ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .accessibilityValue(active ? "Active pane" : "")
                Spacer(minLength: 0)
                Button("Close Pane", systemImage: "xmark") {
                    editor.endSplit(keep: neighbor)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Close " + mode.name + " pane")
                .accessibilityIdentifier("close-" + mode.rawValue + "-pane")
                .disabled(editor.draft != nil)
            }
            .padding(.horizontal, 12).frame(height: 32)
            .background(.bar)
            .overlay(alignment: .bottom) {
                if active { Rectangle().fill(.tint).frame(height: 2).allowsHitTesting(false) }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                editor.activate(mode); editor.focusActive()
            }
            Divider()
            surface(mode)
        }
        .frame(minWidth: 236, maxWidth: .infinity, minHeight: 170, maxHeight: .infinity)
        .clipped()
    }

    @ViewBuilder private func surface(_ mode: Workspace) -> some View {
        Group {
            if mode == .spatial {
                SpatialSurface(editor: editor, pane: editor.space)
            } else if mode == .presentation {
                PresentationSurface(editor: editor, show: editor.presentation)
            } else if let pane = editor.spaces.schedule(mode) {
                PlanningSurface(editor: editor, pane: pane)
            } else if let pane = editor.spaces.pane(mode) {
                DiagramSurface(editor: editor, pane: pane)
            } else {
                mapSurface()
            }
        }.id(mode)
    }
}

private struct DiagramSurface: View {
    let editor: EditorSession
    let pane: DiagramPane
    @State private var targeting = false
    var body: some View {
        DiagramBridge(editor: editor, pane: pane)
            .onGeometryChange(for: CGSize.self, of: \.size) { value in pane.resize(value) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topLeading) { navigation }
            .overlay(alignment: .bottom) {
                GlassEffectContainer(spacing: 5) { controls }
            }
            .overlay {
                if let error = pane.error {
                    ContentUnavailableView(
                        "Can’t Show This Layout", systemImage: "exclamationmark.triangle", description: Text(error)
                    )
                } else if targeting {
                    RoundedRectangle(cornerRadius: 12).strokeBorder(.tint, lineWidth: 3).padding(5)
                }
            }
            .dropDestination(for: URL.self) { items, point in
                guard pane.kind != .radial, let url = items.first, url.isFileURL,
                    UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true,
                    let id = pane.scene?.layout.hit(pane.camera.world(point))
                else { return false }
                editor.activate(pane.workspace)
                Task { await editor.addImage(url, as: .attached(id)) }
                return true
            } isTargeted: {
                targeting = $0
            }
    }

    private var navigation: some View {
        HStack {
            if pane.connecting {
                if pane.connection?.repeated == true {
                    ViewThatFits(in: .horizontal) {
                        Text(
                            pane.connection?.origin == nil
                                ? "Drag between cards or choose the first card" : "Choose the next card"
                        )
                        .lineLimit(1).fixedSize()
                        Text("Connect").fixedSize()
                    }.font(.callout)
                    Divider().frame(height: 14)
                }
                Button(
                    pane.connection?.repeated == true ? "Done" : "Cancel Connection", systemImage: "xmark.circle"
                ) {
                    pane.connection = nil; pane.takeFocus()
                }
                .accessibilityIdentifier("stop-connections")
                .help("Stop drawing connections (Esc)")
            } else if pane.focus != nil {
                Button("Back", systemImage: "chevron.backward") {
                    editor.activate(pane.workspace)
                    editor.focusDiagram(on: editor.breadcrumbs(for: pane).dropLast().last, in: pane)
                }.labelStyle(.iconOnly).help("Focus on the parent")
                Menu {
                    Button("Show Everything") {
                        editor.activate(pane.workspace); editor.focusDiagram(on: nil, in: pane)
                    }
                    Divider()
                    ForEach(editor.breadcrumbs(for: pane), id: \.self) { key in
                        Button(editor.displayFile.map.idea(key)?.title ?? "Idea") {
                            editor.activate(pane.workspace); editor.focusDiagram(on: key, in: pane)
                        }
                    }
                } label: {
                    Text(pane.focus.flatMap { editor.displayFile.map.idea($0)?.title } ?? pane.workspace.name)
                        .lineLimit(1).truncationMode(.middle)
                }.menuStyle(.borderlessButton).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 180)
                    .help("Jump to an ancestor")
            } else if editor.focusID != nil {
                Button("Show Entire Map", systemImage: "arrow.up.left.and.arrow.down.right") { editor.showMap() }
            }
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.primary)
        .padding(.horizontal, pane.connecting || pane.focus != nil || editor.focusID != nil ? 12 : 0)
        .frame(height: 32)
        .canvasControl()
        .padding(12)
        .disabled(editor.draft != nil)
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                if pane.kind == .radial, let idea = editor.current {
                    HStack(spacing: 8) {
                        Text(idea.title.isEmpty ? "Untitled" : String(idea.title.prefix(26)))
                            .lineLimit(1).truncationMode(.tail)
                        if idea.parent != nil {
                            Divider().frame(height: 16)
                            let weight = Double(idea.diagram.importance).formatted(
                                .number.precision(.fractionLength(0...2)))
                            Text(weight).monospacedDigit().fontWeight(.medium)
                                .foregroundStyle(Color(nsColor: .labelColor))
                                .accessibilityHidden(true)
                            Stepper(
                                "Importance", value: Binding(
                                    get: { idea.diagram.importance },
                                    set: { value in
                                        editor.activate(pane.workspace); editor.setImportance(value)
                                    }), in: 0.1...10, step: 0.25
                            ).labelsHidden().fixedSize().accessibilityValue(weight)
                        }
                    }.font(.body).foregroundStyle(.primary).padding(.horizontal, 13).frame(height: 32)
                        .canvasControl().fixedSize()
                } else if pane.kind == .brainstorm {
                    HStack(spacing: 9) {
                        Button("Card", systemImage: "plus.square") { add(.idea) }
                        Button("Group", systemImage: "rectangle.3.group") { add(.group) }
                        Button("List", systemImage: "list.bullet") { add(.list) }
                    }.buttonStyle(.borderless).labelStyle(.titleAndIcon)
                        .font(.callout).padding(.horizontal, 14).frame(height: 32)
                        .canvasControl().fixedSize()
                        .disabled(editor.draft != nil || editor.current?.kind == .flow)
                }
                Spacer(minLength: 8)
                zoom
            }
            zoom
        }.padding(12)
    }

    private func add(_ kind: BoardCard) {
        editor.activate(pane.workspace)
        editor.newCard(kind)
    }

    private var zoom: some View {
        HStack(spacing: 3) {
            Menu {
                DiagramActions(editor: editor, pane: pane)
            } label: {
                Label(pane.workspace.name + " Options", systemImage: "slider.horizontal.3")
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .help("Layout and display options").accessibilityIdentifier(pane.kind.rawValue + "-options")
            Divider().frame(height: 14).padding(.horizontal, 3)
            Button("Zoom Out", systemImage: "minus") {
                activate(); pane.zoom(1 / 1.2)
            }.help("Zoom out")
            Menu {
                Button("Zoom to Fit") {
                    activate(); pane.fit()
                }
                Divider()
                ForEach([25, 50, 75, 100, 125, 150, 200, 400], id: \.self) { value in
                    Button("\(value)%") {
                        activate(); pane.zoom(CGFloat(value) / (100 * pane.camera.scale))
                    }
                }
            } label: {
                Text(pane.camera.percentage)
                    .monospacedDigit().frame(minWidth: 45)
            }.accessibilityLabel("Zoom level").accessibilityValue(pane.camera.percentage)
                .accessibilityIdentifier(pane.kind.rawValue + "-zoom").menuStyle(.borderlessButton).menuIndicator(
                    .hidden
                ).fixedSize()
            Button("Zoom In", systemImage: "plus") {
                activate(); pane.zoom(1.2)
            }.help("Zoom in")
            Button("Zoom to Fit", systemImage: "viewfinder") {
                activate(); pane.fit()
            }.help("Fit this workspace")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 11)
        .frame(height: 32)
        .canvasControl()
        .fixedSize()
    }
    private func activate() { editor.activate(pane.workspace); pane.takeFocus() }
}
