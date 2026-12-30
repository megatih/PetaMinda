import MindaCore
import MindaGeometry
import SwiftUI

struct WorkspaceCommands: Commands {
    @FocusedValue(EditorSession.self) private var editor
    var body: some Commands {
        CommandMenu("Workspace") {
            Group {
                choice(.map).keyboardShortcut("1", modifiers: [.command, .control])
                choice(.brainstorm).keyboardShortcut("2", modifiers: [.command, .control])
                choice(.web).keyboardShortcut("3", modifiers: [.command, .control])
                choice(.groups).keyboardShortcut("4", modifiers: [.command, .control])
                choice(.organization).keyboardShortcut("5", modifiers: [.command, .control])
                choice(.radial).keyboardShortcut("6", modifiers: [.command, .control])
                choice(.time).keyboardShortcut("7", modifiers: [.command, .control])
                choice(.project).keyboardShortcut("8", modifiers: [.command, .control])
                choice(.presentation).keyboardShortcut("9", modifiers: [.command, .control])
                choice(.spatial).keyboardShortcut("0", modifiers: [.command, .control])
                Divider()
                Button("Next Workspace") { editor?.nextWorkspace() }
                Button("Previous Workspace") { editor?.nextWorkspace(reverse: true) }
                Divider()
                Button("Split Side by Side", systemImage: "rectangle.split.2x1") {
                    editor?.splitWorkspace(.beside)
                }
                .keyboardShortcut("\\", modifiers: [.command, .control])
                Button("Split Above and Below", systemImage: "rectangle.split.1x2") {
                    editor?.splitWorkspace(.below)
                }
                .keyboardShortcut("\\", modifiers: [.command, .control, .shift])
                Button("Switch Panes") {
                    guard let editor,
                        let other = editor.spaces.displayed.first(where: { $0 != editor.spaces.active })
                    else { return }
                    editor.activate(other)
                    editor.focusActive()
                }.disabled(editor?.spaces.second == nil)
                Button("Keep Active Pane") { editor?.endSplit() }.disabled(editor?.spaces.second == nil)
                if let editor, editor.spaceActive {
                    Divider()
                    Menu("3D Options") { SpatialOptions(editor: editor) }
                }
                if let editor, editor.slidesActive {
                    Button("Export Presentation…") { editor.presentation.exporting = true }
                        .disabled(editor.presentation.scene == nil)
                    Button("Play Presentation") { editor.play() }.keyboardShortcut(
                        "p", modifiers: [.command, .option])
                    Button("Play in Kiosk Mode") { editor.play(.kiosk, fromStart: true) }.keyboardShortcut(
                        "p", modifiers: [.command, .option, .shift])
                    Divider(); Menu("Presentation Options") { PresentationMenu(editor: editor) }
                }
                if let editor, let pane = editor.activeSchedule {
                    Divider()
                    Menu("Planning") { PlanningMenu(editor: editor, pane: pane) }
                }
                if let editor, let pane = editor.activeDiagram {
                    Divider()
                    Menu(pane.workspace.name + " Options") { DiagramActions(editor: editor, pane: pane) }
                }
            }.disabled(editor == nil || editor?.draft != nil || editor?.contentTool != nil)
        }
    }
    private func choice(_ mode: Workspace) -> some View {
        Toggle(isOn: Binding(get: { editor?.spaces.active == mode }, set: { _ in editor?.changeWorkspace(mode) }))
        {
            Label(mode.name, systemImage: mode.symbol)
        }
    }
}

struct WorkspacePicker: View {
    let editor: EditorSession
    let mode: Workspace
    var splitActions = true
    var body: some View {
        Menu {
            Picker(
                "Workspace",
                selection: Binding(get: { mode }, set: { editor.changeWorkspace($0, replacing: mode) })
            ) {
                ForEach(Workspace.allCases) { item in Label(item.name, systemImage: item.symbol).tag(item) }
            }.pickerStyle(.inline).labelsHidden()
            if splitActions {
                Divider()
                Button("Split Side by Side", systemImage: "rectangle.split.2x1") { editor.splitWorkspace(.beside) }
                Button("Split Above and Below", systemImage: "rectangle.split.1x2") {
                    editor.splitWorkspace(.below)
                }
                if editor.spaces.second != nil {
                    Button("Keep Active Pane", systemImage: "rectangle") { editor.endSplit() }
                }
            }
        } label: {
            Label(mode.name, systemImage: mode.symbol).labelStyle(.titleAndIcon).lineLimit(1)
        }
        .disabled(editor.draft != nil)
        .accessibilityIdentifier(splitActions ? "workspaces" : mode.rawValue + "-picker")
        .help("Switch workspace or split the document")
    }
}

struct DiagramActions: View {
    @FocusedValue(\.libraryPanel) private var library
    let editor: EditorSession
    let pane: DiagramPane
    private func activate() {
        editor.activate(pane.workspace)
        pane.takeFocus()
    }
    private func option(_ key: WritableKeyPath<DiagramOptions, Bool>, _ name: String) -> Binding<Bool> {
        Binding(
            get: { editor.displayFile.map.diagrams[keyPath: key] },
            set: { value in
                activate()
                editor.setDiagramOptions(name) { $0[keyPath: key] = value }
            })
    }
    private var surface: Binding<DiagramPaper> {
        let key: WritableKeyPath<DiagramOptions, DiagramPaper> = pane.kind == .web ? \.webPaper : \.boardPaper
        return Binding(
            get: { editor.displayFile.map.diagrams[keyPath: key] },
            set: { value in
                activate()
                editor.setDiagramOptions("Change Paper") { $0[keyPath: key] = value }
            })
    }
    var body: some View {
        Group {
            if pane.kind == .brainstorm {
                Button("New Card", systemImage: "square") {
                    activate(); editor.newCard(.idea)
                }
                Button("New Small Card", systemImage: "square.resize.down") {
                    activate(); editor.newCard(.idea, small: true)
                }
                Button("New Group", systemImage: "rectangle.3.group") {
                    activate(); editor.newCard(.group)
                }
                Button("New List", systemImage: "list.bullet") {
                    activate(); editor.newCard(.list)
                }
                Divider()
                Button("Swap Cards", systemImage: "arrow.left.arrow.right") {
                    activate(); editor.swapCards()
                }
                .disabled(!editor.canSwapCards)
                Toggle("Compact Layout", isOn: option(\.compact, "Compact Layout"))
                Toggle("Business Style", isOn: option(\.business, "Business Style"))
            }
            if pane.kind == .web {
                Button("Capture Idea", systemImage: "plus.bubble") {
                    activate(); editor.captureBubble()
                }.disabled(!editor.canStructure || pane.connecting)
                Menu("Select Bubble by Position") {
                    ForEach(BubbleDirection.allCases, id: \.self) { direction in
                        Button(direction.rawValue) {
                            activate(); editor.navigateBubbles(direction, in: pane)
                        }
                    }
                }
                Divider()
                Toggle("Curved Lines", isOn: option(\.webCurves, "Curved Lines"))
                Toggle("Show Pictures", isOn: option(\.webImages, "Show Pictures"))
                Toggle("Fit Text", isOn: option(\.webFitText, "Fit Text"))
                Toggle(
                    "Include Ancestors",
                    isOn: Binding(
                        get: { pane.showAncestors },
                        set: { value in
                            activate(); pane.showAncestors = value; editor.refreshDiagrams(); pane.fit()
                        }))
            }
            if pane.kind == .brainstorm || pane.kind == .web {
                Menu("Background") {
                    Picker("Paper", selection: surface) {
                        ForEach(DiagramPaper.allCases, id: \.self) { value in
                            Text(value.rawValue.capitalized).tag(value)
                        }
                    }.pickerStyle(.inline)
                    Divider()
                    Button("Choose Image…") {
                        activate(); editor.choosePaperImage(pane.kind)
                    }
                    Button("Clear Image") {
                        activate();
                        editor.edit("Clear Background") { try $0.setDiagramBackdrop(nil, for: pane.kind) }
                    }.disabled(editor.displayFile.map.diagrams.background(for: pane.kind) == nil)
                }
                Button("Reset Positions") {
                    activate(); editor.resetPlacement(pane.kind)
                }
            }
            if pane.kind == .groups {
                Toggle("Expand on Selection", isOn: option(\.autoExpand, "Expand on Selection"))
                Toggle("Show Pictures", isOn: option(\.groupImages, "Show Pictures"))
                Toggle("Fit Text", isOn: option(\.groupFitText, "Fit Text"))
            }
            if pane.kind == .organization {
                Button("Add Report", systemImage: "plus") {
                    activate(); editor.insert()
                }.disabled(!editor.canStructure)
                Button("Edit Role and Layout…", systemImage: "sidebar.right") {
                    activate(); editor.inspector = true
                }
            }
            if pane.kind == .radial {
                Button("Increase Importance") { adjust(0.25) }
                Button("Decrease Importance") { adjust(-0.25) }
                Button("Reset Importance") {
                    activate(); editor.resetPlacement(.radial)
                }
                Divider()
                Button("Move Earlier") {
                    activate(); editor.reorder(-1)
                }
                Button("Move Later") {
                    activate(); editor.reorder(1)
                }
            } else {
                Button("Illustrations…", systemImage: "photo.stack") {
                    activate(); library?.wrappedValue = .illustrations
                }.disabled(library == nil || library?.wrappedValue != nil || editor.locking)
                Button("Add Image…", systemImage: "photo") {
                    activate()
                    if let id = editor.primary { editor.chooseImage(.attached(id)) }
                }.disabled(!editor.ready)
                if pane.kind != .groups {
                    Button(
                        pane.connecting ? "Stop Connecting" : "Connect Ideas",
                        systemImage: "point.3.connected.trianglepath.dotted"
                    ) {
                        activate()
                        pane.connection = pane.connecting ? nil : .init(repeated: false, origin: editor.primary)
                    }
                    if pane.kind == .brainstorm, !pane.connecting {
                        Button("Draw Connections", systemImage: "pencil.and.outline") {
                            activate(); pane.connection = .init(repeated: true)
                        }
                    }
                }
            }
            Divider()
            Button("Center Selection", systemImage: "viewfinder.circle") {
                activate()
                if let id = editor.primary { pane.reveal(id, centered: true) }
            }.disabled(!editor.hasSelection)
            Button("Focus on Selection", systemImage: "scope") {
                activate(); editor.focusDiagram(on: editor.primary, in: pane)
            }.disabled(!editor.hasSelection)
            Button("Show All Levels") {
                activate(); editor.focusDiagram(on: nil, in: pane)
            }.disabled(pane.focus == nil)
            Divider()
            Button("Expand All") {
                activate(); editor.foldAll(to: nil)
            }
            Button("Collapse to First Level") {
                activate(); editor.foldAll(to: 1)
            }
            Button("Zoom to Fit", systemImage: "viewfinder") {
                activate(); pane.fit()
            }
        }
        .disabled(editor.draft != nil)
    }
    private func adjust(_ amount: CGFloat) {
        activate()
        guard let idea = editor.current, idea.parent != nil else { return }
        editor.setImportance(idea.diagram.importance + amount)
    }
}
