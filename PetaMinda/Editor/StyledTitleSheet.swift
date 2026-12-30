import AppKit
import MindaCore
import SwiftUI

struct StyledTitleSheet: View {
    let editor: EditorSession
    let draft: TitleDraft
    @State private var pad = WritingPad()
    @State private var problem: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Edit Styled Title", systemImage: "textformat").font(.title3.bold())
            Text("Select words to change their appearance, or choose a style before typing.")
                .foregroundStyle(.secondary)
            VStack(spacing: 0) {
                toolbar
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(.quaternary.opacity(0.35))
                Divider()
                WritingSurface(pad: pad, note: nil, title: draft)
            }
            .clipShape(.rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator))
            .frame(minHeight: 170, idealHeight: 195)
            if let problem { Text(problem).foregroundStyle(.red).textSelection(.enabled) }
            HStack {
                if draft.idea.kind == .branch {
                    Label(
                        "The title follows the curve in one line.",
                        systemImage: "point.topleft.down.to.point.bottomright.curvepath"
                    )
                    .foregroundStyle(.secondary).font(.callout)
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply") {
                    guard let text = pad.text else { return }
                    do {
                        try editor.applyStyledTitle(draft, text.attributedString())
                    } catch { problem = error.localizedDescription }
                }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("styled-apply")
            }
        }.padding(21).frame(
            minWidth: 595, idealWidth: 648, maxWidth: .infinity, minHeight: 341, maxHeight: .infinity
        )
        .interactiveDismissDisabled()
    }

    private var toolbar: some View {
        let style = pad.titleStyle
        return HStack(spacing: 10) {
            FamilyChoice(name: "Font", family: Binding(get: { style.family }, set: pad.setFamily))
                .labelsHidden().frame(minWidth: 122, maxWidth: .infinity)
            HStack(spacing: 3) {
                Button("Smaller", systemImage: "minus") { pad.stepSize(-1) }
                    .help("Make text smaller").accessibilityIdentifier("styled-shrink")
                Text(Double(style.size).formatted(.number.precision(.fractionLength(0...1))) + " pt")
                    .monospacedDigit().frame(minWidth: 51)
                Button("Larger", systemImage: "plus") { pad.stepSize(1) }
                    .help("Make text bigger").accessibilityIdentifier("styled-grow")
            }.labelStyle(.iconOnly)
            Divider().frame(height: 21)
            HStack(spacing: 3) {
                Toggle(
                    "Bold", systemImage: "bold",
                    isOn: Binding(
                        get: { style.bold },
                        set: { _ in
                            pad.trait(.boldFontMask); pad.refreshTitle()
                        })
                )
                .help("Bold").keyboardShortcut("b")
                Toggle(
                    "Italic", systemImage: "italic",
                    isOn: Binding(
                        get: { style.italic },
                        set: { _ in
                            pad.trait(.italicFontMask); pad.refreshTitle()
                        })
                )
                .help("Italic").keyboardShortcut("i")
                Toggle(
                    "Underline", systemImage: "underline",
                    isOn: Binding(
                        get: { style.underline },
                        set: { _ in
                            pad.mark(.underlineStyle); pad.refreshTitle()
                        })
                )
                .help("Underline").keyboardShortcut("u")
            }.toggleStyle(.button).labelStyle(.iconOnly)
            ColorPicker(
                "Text Color",
                selection: Binding(
                    get: { Color(nsColor: style.ink) },
                    set: {
                        pad.color(NSColor($0)); pad.refreshTitle()
                    }), supportsOpacity: false
            )
            .labelsHidden().fixedSize().help("Text color")
        }
    }
}
