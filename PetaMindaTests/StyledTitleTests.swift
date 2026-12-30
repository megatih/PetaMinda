import AppKit
import MindaCore
import MindaFiles
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
struct StyledTitleTests {
    private func prepared() throws -> EditorSession {
        var map = MindMap(title: "Anchor", id: "root")
        let id = try map.add(to: "root", title: "Water 東京")
        var label = map.ideas[1].style
        label.fontFamily = "Unavailable Heritage Family"
        label.text = "#036271"
        label.fontSize = 22
        var second = label
        second.fontFamily = "Hiragino Sans"
        second.bold = false
        second.text = "#9A2021"
        map.ideas[1].labelRuns = [LabelRun("Water ", style: label), LabelRun("東京", style: second)]
        let editor = EditorSession(document: MapDocument(MapFile(map: map)))
        editor.select(id)
        return editor
    }

    @Test func styledCopyAndUndo() throws {
        let editor = try prepared()
        let original = editor.document.file
        editor.editStyledTitle()
        let draft = try #require(editor.titleDraft)
        let styled = draft.attributed()
        let text = NSMutableAttributedString(attributedString: styled)
        let run = NSRange(location: 0, length: 5)
        text.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: run)
        text.addAttribute(.link, value: "https://example.invalid", range: run)
        let new = try draft.read(text)
        #expect(new.map(\.text) == ["Water", " ", "東京"])
        #expect(new[0].family == "Unavailable Heritage Family" && new[0].color == "#036271")
        #expect(new[0].underline && !new[1].underline)
        let history = UndoManager()
        history.groupsByEvent = false
        editor.undo = history
        history.beginUndoGrouping()
        try editor.applyStyledTitle(draft, text)
        history.endUndoGrouping()
        let changed = editor.document.file
        #expect(editor.current?.styledTitle == new)
        #expect(try NativePackage.decode(MapDocument.package(changed)) == changed)
        let copy = try IMXReader.read(IMXWriter.write(changed).data)
        #expect(copy.map.ideas[1].title == editor.current?.title)
        #expect(copy.map.ideas[1].styledTitle?.first?.underline == true)
        history.undo()
        editor.synchronize()
        #expect(editor.document.file == original)
        history.redo()
        editor.synchronize()
        #expect(editor.document.file == changed)
        editor.undo = nil
        editor.rename()
        editor.commit("Water 大阪")
        #expect(editor.current?.styledTitle?.last?.color == "#9A2021")
    }

    @Test func rejectionAndCancellation() throws {
        let editor = try prepared()
        let original = editor.document.file
        editor.editStyledTitle()
        let draft = try #require(editor.titleDraft)
        let unchanged = draft.attributed()
        try editor.applyStyledTitle(draft, unchanged)
        #expect(editor.document.file == original && editor.document.revision == 0)
        for bad in ["  \t", "prefix\u{FFFC}", "prefix\u{0}suffix", String(repeating: "x", count: 1_048_576)] {
            #expect(throws: (any Error).self) { try draft.read(NSAttributedString(string: bad)) }
        }
        let malformed = NSMutableAttributedString(string: "Text")
        malformed.addAttribute(.attachment, value: NSTextAttachment(), range: NSRange(location: 1, length: 1))
        #expect(throws: (any Error).self) { try draft.read(malformed) }
        editor.editStyledTitle()
        let stale = try #require(editor.titleDraft)
        editor.titleDraft = nil
        #expect(editor.document.file == original)
        #expect(throws: (any Error).self) { try editor.applyStyledTitle(stale, unchanged) }
        editor.editStyledTitle()
        let expired = try #require(editor.titleDraft)
        editor.editSelection("Recolor") { $0.style.ink = "#BC9533" }
        #expect(throws: (any Error).self) { try editor.applyStyledTitle(expired, unchanged) }
        #expect(editor.current?.style.ink == "#BC9533")
    }
}
