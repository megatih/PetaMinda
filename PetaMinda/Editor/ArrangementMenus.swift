import SwiftUI
import MindaCore
import MindaGeometry
import MindaRender

struct ArrangementMenus: View {
    let editor: EditorSession?
    private var selectionCount: Int {
        guard let editor, editor.ready else { return 0 }
        return editor.scene?.layout.index.topmost(in: Set(editor.selection)).count ?? 0
    }
    private func visual(_ key: ReferenceWritableKeyPath<EditorSession, Bool>) -> Binding<Bool> {
        Binding(get: { editor?[keyPath: key] ?? false }, set: { editor?[keyPath: key] = $0 })
    }
    private func option(_ key: WritableKeyPath<MapArrangement, Bool>) -> Binding<Bool> {
        Binding(
            get: { editor?.displayFile.map.arrangement[keyPath: key] ?? false },
            set: { value in
                editor?.configureArrangement("Change Layout") { $0[keyPath: key] = value }
            })
    }

    var body: some View {
        Button("Arrange Map", systemImage: "point.3.connected.trianglepath.dotted") { editor?.arrange() }
            .keyboardShortcut("l", modifiers: [.shift, .command])
        Button("Arrange Selected Subtrees") { editor?.arrange(selectionOnly: true) }.disabled(
            editor?.ready != true)
        Button("Condense Map") { editor?.arrange(condensing: true) }
        Button("Condense Selection") { editor?.arrange(selectionOnly: true, condensing: true) }
            .disabled(editor?.ready != true || editor?.current?.kind == .flow)
        Toggle("Automatic Layout", isOn: option(\.automatic))
        Menu("Layout Options") {
            Toggle("Compact Branches", isOn: option(\.compact))
            Toggle("Center on Parent", isOn: option(\.centered))
            Toggle("Balance Both Sides", isOn: option(\.balanced))
            Picker(
                "Spacing",
                selection: Binding(
                    get: { editor?.displayFile.map.arrangement.spacing ?? 1 },
                    set: { value in
                        editor?.configureArrangement("Change Spacing") { $0.spacing = value }
                    })
            ) {
                ForEach([0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4] as [CGFloat], id: \.self) { item in
                    Text(Double(item).formatted(.percent)).tag(item)
                }
            }
        }
        Divider()
        Menu("Align and Distribute") {
            ForEach(ArrangementCommand.allCases, id: \.self) { action in
                Button(action.rawValue) { editor?.align(action) }.disabled(selectionCount < action.minimum)
            }
        }.disabled(selectionCount < 2)
        Menu("Swap with Nearby Sibling") {
            Button("Above") { editor?.swapToward(.up) }
            Button("Below") { editor?.swapToward(.down) }
            Button("Left") { editor?.swapToward(.left) }
            Button("Right") { editor?.swapToward(.right) }
        }.disabled(editor?.current?.parent == nil)
        Button("Bring Forward") { editor?.raise(by: 1) }
            .keyboardShortcut("]", modifiers: [.command, .option]).disabled(editor?.ready != true)
        Button("Send Backward") { editor?.raise(by: -1) }
            .keyboardShortcut("[", modifiers: [.command, .option]).disabled(editor?.ready != true)
        Divider()
        Toggle("Show Grid", isOn: visual(\.gridVisible)).keyboardShortcut("g", modifiers: [.option, .command])
        Toggle("Snap to Grid", isOn: option(\.snap))
        Picker(
            "Grid Spacing",
            selection: Binding(
                get: { editor?.displayFile.map.arrangement.grid ?? 20 },
                set: { value in
                    editor?.configureArrangement("Grid Spacing") { $0.grid = value }
                })
        ) {
            ForEach([5, 10, 20, 25, 40, 50, 100], id: \.self) { n in Text("\(n) pt").tag(CGFloat(n)) }
        }
        Toggle("Show Pins", isOn: visual(\.showPins))
        Toggle("Show Branch Numbers", isOn: visual(\.showOrder))
        Toggle("Show Collapse Controls", isOn: visual(\.showFolds))
        Toggle("Show Overview", isOn: visual(\.overview)).keyboardShortcut(
            "m", modifiers: [.shift, .option, .command])
    }
}

struct FlowMenu: View {
    let editor: EditorSession?
    var body: some View {
        Menu("Flowchart") {
            ForEach(FlowSymbol.allCases, id: \.self) { shape in
                Button(shape.name) { editor?.addFlow(shape) }
            }
        }
    }
}
