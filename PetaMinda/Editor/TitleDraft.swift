import AppKit
import MindaCore

struct TitleDraft: Identifiable {
    private static let source = NSAttributedString.Key("PetaMindaOriginalRun")
    let id = UUID()
    let idea: Idea
    let paper: String
    let revision: Int
    private let originals: [LabelRun]
    private let attributes: [[NSAttributedString.Key: Any]]

    init(_ idea: Idea, paper: String, revision: Int) {
        self.idea = idea
        self.paper = paper
        self.revision = revision
        originals = idea.styledTitle ?? [LabelRun(idea.title, style: idea.style)]
        attributes = originals.enumerated().map { slot, run in
            var span = NoteSpan("")
            span.label = run
            span.label.text = "A"
            var values = NoteText.attributed(MapNote([span])).attributes(at: 0, effectiveRange: nil)
            values[Self.source] = slot
            return values
        }
    }

    var typing: [NSAttributedString.Key: Any] { attributes.first ?? [:] }

    var background: NSColor {
        let fill =
            idea.kind == .branch || idea.kind == .floating || idea.style.fill == "none" ? paper : idea.style.fill
        return .ideaColor(fill)
    }

    func displayedFamily(_ font: NSFont, _ values: [NSAttributedString.Key: Any]) -> String {
        if let slot = values[Self.source] as? Int, originals.indices.contains(slot),
            let before = attributes[slot][.font] as? NSFont, before.familyName == font.familyName
        {
            return originals[slot].family
        }
        return font.familyName == NSFont.systemFont(ofSize: 12).familyName ? "" : font.familyName ?? ""
    }

    static func useNewFamily(_ values: inout [NSAttributedString.Key: Any]) {
        values[Self.source] = nil
    }

    func attributed() -> NSAttributedString {
        let text = NSMutableAttributedString()
        for (i, run) in originals.enumerated() {
            text.append(NSAttributedString(string: run.text, attributes: attributes[i]))
        }
        return text
    }

    enum Failure: LocalizedError {
        case empty, attachment, excessive
        var errorDescription: String? {
            switch self {
            case .empty: "Enter a title before applying the formatting."
            case .attachment: "Use the Content menu to attach a picture or file. Titles accept text only."
            case .excessive: "Shorten the title or move some of its content to Notes."
            }
        }
    }

    /// Only supported typography crosses the editor boundary. If a font was
    /// substituted for display, retain the original family on unrelated edits.
    func read(_ text: NSAttributedString) throws -> [LabelRun] {
        guard text.length < 1_048_576, text.string.utf8.count < 1_048_576 else { throw Failure.excessive }
        guard !text.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Failure.empty }
        guard
            !text.string.unicodeScalars.contains(where: {
                $0.value == 0xFFFC || $0.value < 32 && ![9, 10, 13].contains($0.value)
            })
        else { throw Failure.attachment }
        let source = text.string as NSString
        let fonts = NSFontManager.shared
        var result = [LabelRun]()
        var index = 0
        while index < text.length {
            var range = NSRange()
            let values = text.attributes(at: index, effectiveRange: &range)
            guard values[.attachment] == nil else { throw Failure.attachment }
            let saved = (values[Self.source] as? Int).flatMap { originals.indices.contains($0) ? $0 : nil }
            let original = saved.map { attributes[$0] }
            var run = saved.map { originals[$0] } ?? LabelRun("", style: idea.style)
            run.text = source.substring(with: range)
            if let font = values[.font] as? NSFont {
                let before = original?[.font] as? NSFont
                let traits = fonts.traits(of: font)
                let initial = before.map { fonts.traits(of: $0) }
                if before?.familyName != font.familyName || before == nil {
                    run.family =
                        font.familyName == NSFont.systemFont(ofSize: 12).familyName ? "" : font.familyName ?? ""
                }
                if initial?.contains(.boldFontMask) != traits.contains(.boldFontMask) {
                    run.bold = traits.contains(.boldFontMask)
                }
                if initial?.contains(.italicFontMask) != traits.contains(.italicFontMask) {
                    run.italic = traits.contains(.italicFontMask)
                }
                if before?.pointSize != font.pointSize {
                    guard font.pointSize.isFinite else { throw Failure.excessive }
                    run.size = min(240, max(6, font.pointSize))
                }
            }
            if let ink = values[.foregroundColor] as? NSColor, ink != original?[.foregroundColor] as? NSColor,
                let code = ink.mapHex
            {
                run.color = code
            }
            run.underline = (values[.underlineStyle] as? Int ?? 0) != 0
            if result.last?.sameAttributes(as: run) == true {
                result[result.count - 1].text += run.text
            } else {
                guard result.count < 4096 else { throw Failure.excessive }
                result.append(run)
            }
            index = range.upperBound
        }
        return result
    }
}

extension EditorSession {
    var canEditStyledTitle: Bool {
        ready && selection.count == 1 && titleDraft == nil && !locking && !document.isLocked
    }
    func editStyledTitle() {
        guard canEditStyledTitle, let current else { return }
        titleDraft = TitleDraft(current, paper: document.file.map.theme.paper, revision: document.revision)
    }

    func applyStyledTitle(_ editing: TitleDraft, _ content: NSAttributedString) throws {
        guard titleDraft?.id == editing.id, document.revision == editing.revision,
            ready, selection == [editing.idea.id], !locking, !document.isLocked
        else { throw LocalIssue.stale }
        if !content.isEqual(to: editing.attributed()) {
            let runs = try editing.read(content)
            let idea = editing.idea
            if runs != (idea.styledTitle ?? [LabelRun(idea.title, style: idea.style)]) {
                try document.edit("Edit Styled Title", undo: undo) { file in
                    try file.map.modify(idea.id) { $0.setTitleRuns(runs) }
                }
                synchronize()
            }
        }
        titleDraft = nil
    }
}
