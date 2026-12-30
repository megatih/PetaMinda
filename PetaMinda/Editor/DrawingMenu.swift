import MindaCore
import SwiftUI

struct DrawingMenu: View {
    let editor: EditorSession?
    var body: some View {
        ForEach(CanvasTool.allCases) { tool in
            Button(tool.rawValue, systemImage: editor?.tool == tool ? "checkmark" : tool.symbol) {
                editor?.useTool(tool)
            }
            .keyboardShortcut(tool == .branch ? KeyboardShortcut("b", modifiers: [.control, .shift]) : nil)
        }
        Divider()
        Button(
            editor?.shapePalette == true ? "Hide Shape Palette" : "Show Shape Palette",
            systemImage: "square.on.circle"
        ) {
            editor?.shapePalette.toggle()
        }
        FlowMenu(editor: editor)
        Button("Connect Selected Ideas", systemImage: "arrow.up.right") { editor?.addRelationship() }
            .disabled(editor?.selection.count != 2 || editor?.annotation != nil)
            .keyboardShortcut("r", modifiers: [.command, .shift])
        Button("Add Boundary", systemImage: "rectangle.dashed") { editor?.addBoundary() }
            .disabled(editor?.ready != true)
            .keyboardShortcut("u", modifiers: [.command, .shift])
        Button("Branch Artwork…", systemImage: "paintbrush") { editor?.showBranchArt() }
            .disabled(editor?.finishTargets.isEmpty != false)
        Button("Reset Branch Shape", systemImage: "arrow.uturn.backward") { editor?.resetShape() }
            .disabled(editor?.canSplice != true)
        if let editor {
            let map = editor.displayFile.map
            if !map.boundaries.isEmpty || !map.connections.isEmpty {
                Menu("Edit Annotation") {
                    ForEach(map.boundaries) { group in
                        Button(group.title.isEmpty ? "Boundary" : group.title, systemImage: "rectangle.dashed") {
                            editor.inspect(.boundary(group.id))
                        }
                    }
                    ForEach(map.connections) { link in
                        let start = map.idea(link.from)?.title ?? ""
                        let end = map.idea(link.to)?.title ?? ""
                        Button(
                            link.title.isEmpty ? "\(start) → \(end)" : link.title, systemImage: "arrow.up.right"
                        ) {
                            editor.inspect(.connection(link.id))
                        }
                    }
                }
            }
        }
    }
}
