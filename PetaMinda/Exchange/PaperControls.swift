import AppKit
import MindaGeometry
import SwiftUI

struct PaperControls: View {
    let catalog: DrawingCatalog
    @Binding var request: PrintRequest
    @Binding var range: String
    let total: Int?
    let rangeValid: Bool

    var body: some View {
        Form {
            Section("Content") {
                DrawingSelector(choices: $request.drawing, catalog: catalog, entireDeck: true)
                if request.drawing.workspace == .presentation {
                    Picker("Slides per page", selection: $request.perPage) {
                        ForEach([1, 2, 4, 6], id: \.self) { n in Text(n, format: .number).tag(n) }
                    }
                } else {
                    Picker("Scale", selection: $request.paper.scale) {
                        ForEach(PaperSettings.Scale.allCases, id: \.self) { n in Text(n.rawValue).tag(n) }
                    }.accessibilityIdentifier("paper-scale")
                    if request.paper.scale == .grid {
                        Stepper("Columns  \(request.paper.columns)", value: $request.paper.columns, in: 1...16)
                        Stepper("Rows  \(request.paper.rows)", value: $request.paper.rows, in: 1...16)
                    }
                }
                if let total, total > 1 || !range.isEmpty {
                    TextField("Pages", text: $range, prompt: Text("All"))
                        .help("Leave empty for all pages or enter a range such as 1, 3–5.")
                    if !rangeValid {
                        Text("Choose pages between 1 and \(total), separated by commas or dashes.")
                            .font(.callout).foregroundStyle(.red)
                    }
                }
            }
            Section("Paper") {
                Picker("Size", selection: $request.paper.format) {
                    ForEach(PaperSettings.Format.allCases, id: \.self) { n in Text(n.rawValue).tag(n) }
                }
                if request.paper.format == .custom {
                    length("First edge", value: $request.paper.custom.width)
                    length("Second edge", value: $request.paper.custom.height)
                }
                Picker("Orientation", selection: $request.paper.direction) {
                    ForEach(PaperSettings.Direction.allCases, id: \.self) { n in Text(n.rawValue).tag(n) }
                }
            }
            Section("Margins") {
                length("Top", value: $request.paper.margins.top)
                length("Bottom", value: $request.paper.margins.bottom)
                length("Left", value: $request.paper.margins.leading)
                length("Right", value: $request.paper.margins.trailing)
            }
            Section("Headers and Footers") {
                TextField("Header", text: $request.paper.header, prompt: Text("Optional"))
                TextField("Footer", text: $request.paper.footer, prompt: Text("Optional"))
                Toggle("Page numbers", isOn: $request.paper.numbered)
                ExportTypeface(label: "Font", family: $request.paper.font)
                Stepper(
                    "Size  \(Int(request.paper.fontSize)) pt", value: $request.paper.fontSize, in: 6...48, step: 1)
                ColorPicker(
                    "Text color",
                    selection: Binding {
                        Color(nsColor: .ideaColor(request.paper.color))
                    } set: { newValue in
                        if let code = NSColor(newValue).mapHex { request.paper.color = code }
                    }, supportsOpacity: false)
            }
        }.formStyle(.grouped).scrollContentBackground(.hidden)
    }

    private func length(_ title: LocalizedStringKey, value: Binding<CGFloat>) -> some View {
        HStack {
            TextField(
                title,
                value: Binding<Double>(
                    get: { Double(value.wrappedValue) }, set: { value.wrappedValue = CGFloat($0) }),
                format: .number.grouping(.never).precision(.fractionLength(0...2))
            )
            .multilineTextAlignment(.trailing)
            Text("pt").foregroundStyle(.secondary)
        }
    }
}
