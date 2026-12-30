import MindaCore
import SwiftUI

struct InsertMenu: View {
    let editor: EditorSession?

    var body: some View {
        Menu("Insert") {
            Button("Parent Branch") { editor?.insert(.above) }
                .keyboardShortcut(.return, modifiers: [.option, .command])
                .disabled(editor?.current?.parent == nil)
            Button("Intermediate Branch") { editor?.insert(.below) }
                .keyboardShortcut(.return, modifiers: [.shift, .command])
                .disabled(editor?.canStructure != true)
            Button("Previous Sibling") { editor?.insert(.preceding) }
                .disabled(editor?.canStructure != true)
            Menu("Box") {
                Button("Parent") { editor?.insert(.above, kind: .box) }
                    .keyboardShortcut(.return, modifiers: [.option, .shift, .command])
                    .disabled(editor?.current?.parent == nil)
                Button("Intermediate Idea") { editor?.insert(.below, kind: .box) }
                Button("Previous Sibling") { editor?.insert(.preceding, kind: .box) }
                Button("Next Sibling") { editor?.insert(.following, kind: .box) }
            }
            .disabled(editor?.canStructure != true)
            Divider()
            Button("Central Idea") { editor?.createRoot(.central) }
            Button("Floating Text") { editor?.createRoot(.floating) }
        }
    }
}

struct StructureMenu: View {
    let editor: EditorSession?

    var body: some View {
        Menu("Structure") {
            Button("Move Earlier") { editor?.reorder(-1) }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
            Button("Move Later") { editor?.reorder(1) }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
            Button("Promote") { editor?.indent(out: true) }
                .keyboardShortcut("[", modifiers: .command)
            Button("Demote") { editor?.indent(out: false) }
                .keyboardShortcut("]", modifiers: .command)
            Button("Swap Locations") { editor?.swap() }.disabled(editor?.canSwap != true)
            Button("Move Under Last Selected Idea") { editor?.attachToPrimary() }
                .disabled((editor?.selection.count ?? 0) < 2)
            Divider()
            Button("Convert to Box") { editor?.convert(.box) }.disabled(editor?.canSplice != true)
            Button("Convert to Branch") { editor?.convert(.branch) }
                .disabled(editor?.canSplice != true || editor?.current?.imageKey != nil)
            Button("Make Central Idea") { editor?.detach() }.disabled(editor?.canDetach(as: .central) != true)
            Button("Make Floating Text") { editor?.detach(as: .floating) }
                .disabled(editor?.canDetach(as: .floating) != true)
            Button("Duplicate as Central Idea") { editor?.duplicate(asCenter: true) }
                .disabled(editor?.canSplice != true)
            Divider()
            Button("Delete and Keep Children", role: .destructive) { editor?.deleteKeepingChildren() }
                .disabled(editor?.canSplice != true)
        }
        .disabled(editor?.ready != true)
    }
}

struct SelectionMenu: View {
    let editor: EditorSession?
    var body: some View {
        Menu("Select Ideas") {
            Button("All Visible Ideas") { editor?.select(.all) }
            Button("Deselect All") { editor?.select(SelectionScope.none) }
            Button("Invert Selection") { editor?.select(.inverse) }
            Divider()
            Button("Parent") { editor?.select(.parent) }
            Button("Children") { editor?.select(.children) }
            Button("Siblings") { editor?.select(.siblings) }
            Button("Ancestors") { editor?.select(.ancestors) }
            Button("Descendants") { editor?.select(.descendants) }
            Button("Branch and Descendants") { editor?.select(.branch) }
            Button("Branch, Boundaries and Relationships") { editor?.selectBranchWithAnnotations() }
                .disabled(editor?.ready != true || editor?.spaces.active != .map)
            Button("Siblings and Ancestors") { editor?.select(.siblingsAndAncestors) }
            Button("Siblings and Descendants") { editor?.select(.siblingsAndDescendants) }
            Divider()
            Menu("Along the Hierarchy") {
                Button("First Sibling") { editor?.select(.first) }
                Button("Previous Sibling") { editor?.select(.previous) }
                Button("Next Sibling") { editor?.select(.next) }
                Button("Last Sibling") { editor?.select(.last) }
                Divider()
                Button("Parent Level") { editor?.select(.previousLevel) }
                Button("Current Level") { editor?.select(.sameLevel) }
                Button("Child Level") { editor?.select(.nextLevel) }
            }
            Menu("Extend Selection") {
                Button("Previous Sibling") { editor?.select(.previous, extending: true) }
                Button("Next Sibling") { editor?.select(.next, extending: true) }
                Button("Parent") { editor?.select(.parent, extending: true) }
                Button("Children") { editor?.select(.children, extending: true) }
            }
        }
    }
}

struct TreeOptionsMenu: View {
    static let levels = 1...9
    let editor: EditorSession?
    var body: some View {
        Menu("Pins") {
            Group {
                Button("Pin Selected") { editor?.pin(true) }
                Button("Pin with Ancestors") { editor?.pin(true, scope: .ancestry) }
                Button("Pin with Descendants") { editor?.pin(true, scope: .subtree) }
                Divider()
                Button("Unpin Selected") { editor?.pin(false) }
                Button("Unpin with Ancestors") { editor?.pin(false, scope: .ancestry) }
                Button("Unpin with Descendants") { editor?.pin(false, scope: .subtree) }
            }.disabled(editor?.ready != true)
            Button("Unpin All") { editor?.unpinAll() }
        }
        Menu("Visibility") {
            Button("Expand All") { editor?.foldAll(to: nil) }
            Button("Collapse All") { editor?.foldAll(to: 0) }
            Menu("Show Through Level") {
                ForEach(Self.levels, id: \.self) { level in
                    Button("Level \(level)") { editor?.foldAll(to: level) }
                }
            }
            Divider()
            Button("Hide Selected Branches") { editor?.hideSelection() }.disabled(editor?.canHide != true)
            Button("Show All Ideas") { editor?.showAll() }
        }
        if editor?.focusID != nil {
            Button("Show Entire Map") { editor?.showMap() }
        } else {
            Button("Focus on Branch", systemImage: "scope") { editor?.focusSelection() }
                .disabled(editor?.ready != true)
        }
    }
}
