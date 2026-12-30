import SwiftUI
import MindaCore
import MindaGeometry
import MindaRender

/// Use a local draft so that typing a signed decimal commits as one undoable operation.
struct MeasureEntry: View {
    let name: String
    let value: CGFloat
    var range: ClosedRange<CGFloat> = -100_000_000...100_000_000
    let update: (CGFloat) -> Void
    @State private var text = ""
    @FocusState private var editing: Bool

    private var formatted: String {
        Double(value).formatted(.number.grouping(.never).precision(.fractionLength(0...4)))
    }
    var body: some View {
        TextField(name, text: $text)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .focused($editing)
            .onChange(of: formatted, initial: true) { _, _ in if !editing { text = formatted } }
            .onSubmit(commit)
            .onChange(of: editing) { _, focus in if !focus { commit() } }
            .onExitCommand {
                text = formatted; editing = false
            }
    }
    private func commit() {
        guard text != formatted else { return }
        guard let number = try? FloatingPointFormatStyle<Double>.number.parseStrategy.parse(text), number.isFinite
        else { text = formatted; return }
        let bounded = min(range.upperBound, max(range.lowerBound, CGFloat(number)))
        if bounded != value { update(bounded) }
        text = Double(bounded).formatted(.number.grouping(.never).precision(.fractionLength(0...4)))
    }
}

struct PrecisionInspector: View {
    let editor: EditorSession
    let idea: Idea
    var body: some View {
        if idea.kind == .flow {
            Section("Flowchart") {
                Picker(
                    "Symbol",
                    selection: Binding(
                        get: { idea.flowSymbol ?? .process },
                        set: { symbol in
                            editor.editSelection("Change Symbol") { $0.flowSymbol = symbol }
                        })
                ) {
                    ForEach(FlowSymbol.allCases, id: \.self) { item in Text(item.name).tag(item) }
                }
            }
        }
        Section {
            DisclosureGroup("Position and Size") {
                if editor.selection.count == 1 {
                    MeasureEntry(name: "X", value: idea.position.x) { x in
                        editor.setPosition(CGPoint(x: x, y: idea.position.y))
                    }
                    MeasureEntry(name: "Y", value: idea.position.y) { y in
                        editor.setPosition(CGPoint(x: idea.position.x, y: y))
                    }
                }
                if idea.kind != .branch {
                    MeasureEntry(name: "Width", value: idea.size.width, range: 32...1_000_000) { width in
                        editor.setDimensions(CGSize(width: width, height: idea.size.height))
                    }
                    MeasureEntry(name: "Height", value: idea.size.height, range: 24...1_000_000) { height in
                        editor.setDimensions(CGSize(width: idea.size.width, height: height))
                    }
                }
                Stepper(
                    "Layer \(idea.style.layer)", onIncrement: { editor.raise(by: 1) },
                    onDecrement: { editor.raise(by: -1) })
                Toggle("Pinned", isOn: Binding(get: { idea.pinned }, set: { editor.pin($0) }))
                if let level = editor.scene?.layout.index.siblings(of: idea.id),
                    let rank = level.firstIndex(of: idea.id), level.count > 1
                {
                    Stepper(
                        "Order \(rank+1) of \(level.count)", onIncrement: { editor.reorder(1) },
                        onDecrement: { editor.reorder(-1) })
                }
            }
            if idea.parent != nil {
                DisclosureGroup("Branch Shape") { branchControls }
            }
            if idea.kind == .box || idea.kind == .central && idea.imageKey == nil {
                DisclosureGroup("Box Style") { boxControls }
            }
        }
    }

    @ViewBuilder private var branchControls: some View {
        let automatic = editor.displayFile.map.theme.organic
        Picker(
            "Curve",
            selection: Binding(
                get: { Int(idea.attributes["organic"] ?? "") ?? automatic },
                set: { value in
                    editor.editSelection("Branch Curve") { item in
                        item.attributes["organic"] = String(value); item.guides = []
                    }
                })
        ) {
            ForEach(["Gentle", "Sweep", "Organic", "Tight", "Angular", "Rounded", "Straight"].indices, id: \.self)
            { i in
                Text(["Gentle", "Sweep", "Organic", "Tight", "Angular", "Rounded", "Straight"][i]).tag(i)
            }
        }
        if let path = editor.scene?.layout.branches[idea.id] {
            MeasureEntry(name: "Base", value: path.start, range: 0...1000) { value in
                editor.editSelection("Branch Base") {
                    $0.style.startWidth = value; $0.attributes["manualStroke"] = "true"
                }
            }
            MeasureEntry(name: "Tip", value: path.end, range: 0...1000) { value in
                editor.editSelection("Branch Tip") {
                    $0.style.endWidth = value; $0.attributes["manualStroke"] = "true"
                }
            }
        }
        if idea.kind == .branch {
            let delta = idea.labelOffset ?? .zero
            MeasureEntry(name: "Label X", value: delta.x) { x in
                editor.editSelection("Label Offset") { $0.labelOffset = CGPoint(x: x, y: delta.y) }
            }
            MeasureEntry(name: "Label Y", value: delta.y) { y in
                editor.editSelection("Label Offset") { $0.labelOffset = CGPoint(x: delta.x, y: y) }
            }
        }
        if editor.selection.count == 1 {
            let points = editor.scene?.layout.handles(for: idea) ?? []
            HStack {
                Button("Add Bend") { editor.addGuide() }
                Button("Remove") { editor.deleteLastGuide() }.disabled(idea.guides.isEmpty)
            }.controlSize(.small)
            if !idea.guides.isEmpty {
                ForEach(points.indices, id: \.self) { i in
                    DisclosureGroup("Bend \(i+1)") {
                        MeasureEntry(name: "X", value: points[i].x) { x in
                            editor.setBend(i, at: CGPoint(x: x, y: points[i].y))
                        }
                        MeasureEntry(name: "Y", value: points[i].y) { y in
                            editor.setBend(i, at: CGPoint(x: points[i].x, y: y))
                        }
                    }
                }
            }
        }
        Button("Reset Shape") { editor.resetShape() }
    }

    @ViewBuilder private var boxControls: some View {
        Picker(
            "Border",
            selection: Binding(
                get: { idea.style.shape },
                set: { name in
                    editor.editSelection("Border Shape") { $0.style.shape = name }
                })
        ) {
            Text("Rectangle").tag("rectangle")
            Text("Ellipse").tag("boxEllipse")
            Text("Cloud").tag("boxCloud")
            Text("Wave").tag("boxWaveRectangle")
            Text("Callout").tag("boxCallout")
            Text("Star").tag("boxStarFive")
            Text("Burst").tag("boxExplosion")
            Text("Brackets").tag("boxBracket")
        }
        Toggle(
            "Rounded Corners",
            isOn: Binding(
                get: { idea.style.rounded },
                set: { state in editor.editSelection("Round Corners") { $0.style.rounded = state } }))
        MeasureEntry(name: "Border Width", value: idea.style.strokeWidth, range: 0...1000) { value in
            editor.editSelection("Border Width") { $0.style.strokeWidth = value }
        }
        ColorPicker(
            "Border Color",
            selection: Binding(
                get: { idea.attributes["boxBorder"] ?? idea.style.ink },
                set: { ink in
                    editor.editSelection("Border Color") { $0.attributes["boxBorder"] = ink }
                }
            ).swatch, supportsOpacity: false)
    }
}
