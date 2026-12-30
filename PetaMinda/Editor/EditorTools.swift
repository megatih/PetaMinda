import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct EditorTools: CustomizableToolbarContent {
    @Bindable var editor: EditorSession
    var body: some CustomizableToolbarContent {
        ToolbarItem(id: "workspace", placement: .primaryAction) {
            WorkspacePicker(editor: editor, mode: editor.spaces.active)
        }
        ToolbarItem(id: "branch", placement: .primaryAction) {
            if editor.slidesActive {
                Menu("Add Slides", systemImage: "plus") { AddSlidesMenu(editor: editor) }.disabled(
                    editor.draft != nil)
            } else if editor.activeSchedule != nil {
                Button("Add Task…", systemImage: "plus") { editor.newPlan(.task) }
                    .help("Add a scheduled idea").accessibilityIdentifier("add-task")
                    .disabled(editor.draft != nil)
            } else {
                Button("Add Branch", systemImage: "plus") { editor.insert() }
                    .help(BranchShortcut.current.hint)
                    .accessibilityIdentifier("add-branch")
                    .disabled(!editor.canStructure)
            }
        }
        ToolbarItem(id: "box", placement: .primaryAction) {
            if editor.spaceActive {
                Button("Choose 3D Object…", systemImage: "cube") {
                    editor.space.library = true
                }.accessibilityIdentifier("space-library").disabled(!editor.ready).help("Choose a 3D object")
            } else if editor.slidesActive {
                Button("Play Presentation", systemImage: "play.fill") { editor.play() }
                    .disabled(editor.presentation.scene == nil || editor.draft != nil)
                    .accessibilityIdentifier("play-show")
                    .help("Play from the current slide. Press Escape to exit.")
            } else if editor.activeSchedule != nil {
                Button("Add Milestone…", systemImage: "diamond") { editor.newPlan(.milestone) }
                    .help("Add a milestone").accessibilityIdentifier("add-milestone").disabled(editor.draft != nil)
            } else {
                Button("Add Box", systemImage: "plus.rectangle") { editor.insert(kind: .box) }
                    .help("Add a box (Option-Tab)")
                    .disabled(!editor.canStructure)
            }
        }
        ToolbarItem(id: "drawing", placement: .primaryAction) {
            if editor.spaceActive {
                Menu("3D Options", systemImage: "slider.horizontal.3") { SpatialOptions(editor: editor) }
                    .disabled(editor.draft != nil).help("Camera, sky and display settings")
            } else if editor.slidesActive {
                Menu("Presentation Options", systemImage: "slider.horizontal.3") {
                    PresentationMenu(editor: editor)
                }
            } else if let pane = editor.activeSchedule {
                Menu("Planning", systemImage: "slider.horizontal.3") { PlanningMenu(editor: editor, pane: pane) }
                    .help("Timeline settings, columns and task actions")
            } else if let pane = editor.activeDiagram {
                Menu(pane.workspace.name + " Options", systemImage: "slider.horizontal.3") {
                    DiagramActions(editor: editor, pane: pane)
                }.accessibilityIdentifier("diagram-options-" + pane.workspace.rawValue)
                    .help("Change layout and appearance")
                    .disabled(editor.draft != nil)
            } else {
                Menu {
                    DrawingMenu(editor: editor)
                } label: {
                    Label(
                        "Drawing Tools",
                        systemImage: editor.tool == .select ? "scribble.variable" : editor.tool.symbol
                    )
                }
                .accessibilityIdentifier("drawing-tools")
                .help("Choose a drawing tool or edit an annotation")
                .disabled(editor.draft != nil)
            }
        }
        ToolbarItem(id: "content", placement: .primaryAction) {
            Menu("Content", systemImage: "paperclip") { ContentMenu(editor: editor) }
                .accessibilityIdentifier("content-tools")
                .help("Notes, links, media and tags")
                .disabled(editor.draft != nil)
        }
        ToolbarItem(id: "themes", placement: .primaryAction) {
            Button("Themes", systemImage: "paintpalette") { editor.designSession = DesignSession(editor) }
                .disabled(editor.draft != nil || editor.designSession != nil)
                .help("Themes (Control-Command-Y)").accessibilityIdentifier("map-themes")
        }
        ToolbarItem(id: "edit", placement: .primaryAction) {
            Button(editor.activeSchedule == nil ? "Edit Idea" : "Task Details…", systemImage: "pencil") {
                if editor.activeSchedule == nil { editor.rename() } else { editor.openTask() }
            }
            .help(editor.activeSchedule == nil ? "Edit the selected idea (Space)" : "Open task details (Space)")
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
        ToolbarItem(id: "find", placement: .primaryAction) {
            Button("Find", systemImage: "magnifyingglass") { editor.openFind() }.help("Find in Map (Command-F)")
                .disabled(editor.draft != nil)
        }.defaultCustomization(.hidden)
        ToolbarItem(id: "fit", placement: .primaryAction) {
            Button("Zoom to Fit", systemImage: "arrow.up.left.and.down.right.magnifyingglass") {
                editor.fitActive()
            }
        }.defaultCustomization(.hidden)
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(id: "inspector", placement: .primaryAction) {
            Button("Inspector", systemImage: "sidebar.right") { editor.inspector.toggle() }
                .help("Show or hide the inspector")
                .accessibilityIdentifier("show-inspector")
        }
    }
}
