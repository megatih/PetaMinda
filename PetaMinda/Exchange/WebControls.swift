import AppKit
import MindaFiles
import SwiftUI

struct WebControls: View {
    @Binding var options: WebOptions
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            HStack {
                Picker("Contents", selection: $options.depth) {
                    Text("No navigation").tag(0)
                    Text("Main ideas").tag(1)
                    ForEach(2...6, id: \.self) { n in Text("Through level \(n)").tag(n) }
                }
                Spacer()
                ColorPicker(
                    "Accent",
                    selection: Binding {
                        Color(nsColor: .ideaColor(options.accent))
                    } set: { value in
                        if let code = NSColor(value).mapHex { options.accent = code }
                    }, supportsOpacity: false)
            }
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                GridRow {
                    Toggle("Map overview", isOn: $options.overview).frame(maxWidth: .infinity, alignment: .leading)
                    Toggle("Idea pictures", isOn: $options.pictures).frame(
                        maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    Toggle("Include notes", isOn: $options.includeNotes)
                    Toggle("Floating ideas", isOn: $options.floating)
                }
            }
            Toggle("Make web and email links clickable", isOn: $options.externalLinks)
            HStack(spacing: 16) {
                ExportTypeface(label: "Headings", family: $options.headingFont)
                ExportTypeface(label: "Text", family: $options.bodyFont)
            }.controlSize(.small)
        }
    }
}
