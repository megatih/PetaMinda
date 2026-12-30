import AppKit
import MindaCore
import Observation

@Observable
final class TitleSelection {
    var family = ""
    var size: CGFloat = 17
    var ink = NSColor.labelColor
    var bold = false
    var italic = false
    var underline = false
}

extension WritingPad {
    func textViewDidChangeSelection(_ notification: Notification) { refreshTitle() }
    func textViewDidChangeTypingAttributes(_ notification: Notification) { refreshTitle() }
    func textDidChange(_ notification: Notification) { refreshTitle() }

    func refreshTitle() {
        guard let title, let text else { return }
        let range = text.selectedRange()
        let attrs =
            range.length == 0 || range.location >= text.string.utf16.count
            ? text.typingAttributes : text.attributedString().attributes(at: range.location, effectiveRange: nil)
        let face = attrs[.font] as? NSFont ?? NSFont.systemFont(ofSize: title.idea.style.fontSize)
        let traits = NSFontManager.shared.traits(of: face)
        titleStyle.family = title.displayedFamily(face, attrs)
        titleStyle.size = face.pointSize
        titleStyle.ink = attrs[.foregroundColor] as? NSColor ?? .labelColor
        titleStyle.bold = traits.contains(.boldFontMask)
        titleStyle.italic = traits.contains(.italicFontMask)
        titleStyle.underline = (attrs[.underlineStyle] as? Int ?? 0) != 0
    }

    func setFamily(_ family: String) {
        let manager = NSFontManager.shared
        transform { attrs in
            let old = attrs[.font] as? NSFont ?? .systemFont(ofSize: 17)
            let traits = manager.traits(of: old).intersection([.boldFontMask, .italicFontMask])
            let changed =
                family.isEmpty
                ? NSFont.systemFont(ofSize: old.pointSize)
                : manager.font(withFamily: family, traits: traits, weight: 5, size: old.pointSize)
                    ?? NSFont(name: family, size: old.pointSize)
            guard let changed else { return }
            attrs[.font] = manager.convert(changed, toHaveTrait: traits)
            TitleDraft.useNewFamily(&attrs)
        }
        refreshTitle()
    }

    func stepSize(_ delta: CGFloat) {
        transform { attrs in
            let old = attrs[.font] as? NSFont ?? .systemFont(ofSize: 17)
            let target =
                delta > 0
                ? max(old.pointSize, min(240, old.pointSize + delta))
                : min(old.pointSize, max(6, old.pointSize + delta))
            attrs[.font] = NSFontManager.shared.convert(old, toSize: target)
        }
        refreshTitle()
    }
}
