import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct DiagramInspector: View {
    let editor: EditorSession
    let idea: Idea
    let pane: DiagramPane
    @State private var subtitle = ""
    @FocusState private var editingRole: Bool

    var body: some View {
        Section(pane.workspace.name) {
            switch pane.kind {
            case .brainstorm: card
            case .organization: chart
            case .radial:
                if idea.parent != nil {
                    Stepper(value: binding(\.importance, "Change Importance"), in: 0.1...10, step: 0.1) {
                        LabeledContent(
                            "Importance",
                            value: Double(idea.diagram.importance).formatted(
                                .number.precision(.fractionLength(0...2))))
                    }
                    HStack {
                        Button("Move Earlier", systemImage: "arrow.counterclockwise") { editor.reorder(-1) }
                        Button("Move Later", systemImage: "arrow.clockwise") { editor.reorder(1) }
                    }
                    Button("Reset Weight") { editor.setImportance(1) }
                } else {
                    Text(
                        "Select a sector to change its share of the ring. Drag the handle on its edge, or adjust importance here."
                    )
                    .font(.callout).foregroundStyle(.secondary)
                }
            case .groups, .web:
                Button("Center Idea", systemImage: "viewfinder.circle") { pane.reveal(idea.id, centered: true) }
                Button("Focus Here", systemImage: "scope") { editor.focusDiagram(on: idea.id, in: pane) }
                if pane.focus != nil { Button("Show All Levels") { editor.focusDiagram(on: nil, in: pane) } }
            }
            Menu("Workspace Options") { DiagramActions(editor: editor, pane: pane) }
        }
    }
    @ViewBuilder private var chart: some View {
        if editor.selection.count == 1 {
            TextField("Role or subtitle", text: $subtitle, axis: .vertical)
                .focused($editingRole).lineLimit(1...4)
                .accessibilityIdentifier("report-subtitle")
                .onSubmit { applyRole() }
                .onChange(of: editingRole) { _, value in if !value { applyRole() } }
                .onChange(of: idea.diagram.subtitle, initial: true) { _, value in subtitle = value }
        }
        Picker("Reports", selection: binding(\.vertical, "Arrange Reports")) {
            Text("Automatic").tag(Bool?.none)
            Text("Horizontal").tag(false as Bool?)
            Text("Vertical").tag(true as Bool?)
        }
        Button("Add Report", systemImage: "plus") { editor.insert() }.disabled(!editor.canStructure)
    }

    @ViewBuilder private var card: some View {
        Picker("Type", selection: binding(\.card, "Change Card")) {
            ForEach(BoardCard.allCases, id: \.self) { kind in
                Text(kind == .idea ? "Card" : kind.rawValue.capitalized).tag(kind)
            }
        }
        Toggle("Small Card", isOn: binding(\.small, "Small Card"))
            .disabled(idea.diagram.card == .group || idea.diagram.card == .list)
        ColorPicker(
            "Card", selection: color(\.fill, default: idea.style.ink, name: "Card Color"), supportsOpacity: false)
        ColorPicker(
            "Title", selection: color(\.textColor, default: "#152D3A", name: "Card Title Color"),
            supportsOpacity: false)
        Picker("Typeface", selection: binding(\.typeface, "Card Typeface")) {
            Text("Automatic").tag(String?.none)
            ForEach(Self.fonts, id: \.self) { family in Text(family).tag(family as String?) }
        }
        Stepper(value: optional(\.pointSize, default: 18, name: "Card Text Size"), in: 8...96) {
            LabeledContent("Size", value: "\(Int(idea.diagram.pointSize ?? 18)) pt")
        }
        HStack {
            Toggle("Bold", systemImage: "bold", isOn: optional(\.bold, default: false, name: "Bold Card Title"))
            Toggle(
                "Italic", systemImage: "italic",
                isOn: optional(\.italic, default: false, name: "Italic Card Title"))
        }.toggleStyle(.button).labelStyle(.iconOnly)
        Button("Clear Card Formatting") {
            editor.changeCards("Clear Card Formatting") {
                $0.fill = nil; $0.textColor = nil; $0.typeface = nil; $0.pointSize = nil; $0.bold = nil;
                $0.italic = nil
            }
        }
    }

    private static let fonts = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }.sorted()
    private func binding<T>(_ key: WritableKeyPath<IdeaDiagram, T>, _ name: String) -> Binding<T> {
        Binding(
            get: { idea.diagram[keyPath: key] },
            set: { value in editor.changeCards(name) { $0[keyPath: key] = value } })
    }
    private func optional<T>(_ key: WritableKeyPath<IdeaDiagram, T?>, default fallback: T, name: String)
        -> Binding<T>
    {
        Binding(
            get: { idea.diagram[keyPath: key] ?? fallback },
            set: { value in editor.changeCards(name) { $0[keyPath: key] = value } })
    }
    private func color(_ key: WritableKeyPath<IdeaDiagram, String?>, default fallback: String, name: String)
        -> Binding<Color>
    {
        Binding(
            get: { Color(cgColor: .mapColor(idea.diagram[keyPath: key] ?? fallback)) },
            set: { value in
                guard let rgb = NSColor(value).usingColorSpace(.sRGB) else { return }
                let code = String(
                    format: "#%02X%02X%02X", Int(round(rgb.redComponent * 255)),
                    Int(round(rgb.greenComponent * 255)), Int(round(rgb.blueComponent * 255)))
                editor.changeCards(name) { $0[keyPath: key] = code }
            })
    }
    private func applyRole() {
        guard editor.primary == idea.id, editor.selection.count == 1, subtitle != idea.diagram.subtitle else {
            return
        }
        editor.changeCards("Edit Role") { $0.subtitle = subtitle }
    }
}
