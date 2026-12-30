import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct FindSessionTests {
    func sample() -> EditorSession {
        var map = MindMap(title: "Clouds", id: "sky")
        var beta = Idea(id: "b", parent: "sky", title: "Sun")
        beta.collapsed = true
        var water = Idea(id: "d", parent: "sky", title: "Rain")
        water.content.comments = [MapComment("Cloudy at times", author: "Rin")]
        water.isHidden = true
        map.ideas += [beta, Idea(id: "c", parent: "b", title: "Cloud study"), water]
        return EditorSession(document: MapDocument(MapFile(map: map)))
    }

    @Test func searchDoesNotWriteToMap() async throws {
        let editor = sample()
        let original = editor.document.file
        editor.openFind()
        editor.find.query.text = "cloud"
        await editor.findNow()
        #expect(editor.find.hits.map(\.id) == ["sky", "c", "d"])
        editor.stepHit(-1)
        #expect(editor.primary == "d" && editor.scene?.regions["d"] != nil)
        editor.stepHit(1)
        #expect(editor.primary == "sky")
        editor.selectMatches()
        #expect(editor.selection == ["sky", "c", "d"])
        editor.find.query.field = .comments
        editor.find.query.mode = .showChildren
        await editor.findNow()
        editor.setFiltered(true)
        #expect(editor.scene?.layout.index.visible == ["d"])
        #expect(editor.scene?.map.ideas.first?.title == "Rain")
        editor.find.query.regex = true
        editor.find.query.text = "["
        await editor.findNow()
        #expect(editor.find.error != nil && editor.scene?.layout.index.visible == ["d"])
        editor.closeFind()
        #expect(editor.scene?.layout.index.visible == ["sky", "b"])
        #expect(editor.document.file == original && editor.document.revision == 0)
        #expect(!editor.find.visible && !editor.find.filtered)
    }

    @Test func replacementsAndPresets() async throws {
        let editor = sample()
        editor.openFind(replace: true)
        editor.find.query.text = "missing"
        await editor.findNow()
        #expect(editor.find.hits.isEmpty && !editor.canReplace)
        editor.find.query.text = "cloud"
        await editor.findNow()
        editor.saveFilter("Weather")
        let preset = try #require(editor.document.file.map.savedFilters.first)
        #expect(preset.search == editor.find.query && preset.name == "Weather")
        editor.deleteFilter(preset.id)
        #expect(editor.document.file.map.savedFilters.isEmpty)
        let undo = UndoManager()
        undo.groupsByEvent = false
        editor.undo = undo
        let old = editor.document.file
        editor.find.replacement = "Space"
        await editor.findNow()
        #expect(editor.canReplace)
        undo.beginUndoGrouping()
        editor.replaceTitles(all: true)
        undo.endUndoGrouping()
        #expect(editor.document.file.map.title == "Spaces")
        #expect(editor.document.file.map.idea("c")?.title == "Space study")
        #expect(editor.document.file.map.idea("d")?.content == old.map.idea("d")?.content)
        #expect(!editor.canReplace)
        undo.undo()
        editor.synchronize()
        #expect(editor.document.file == old)
    }

    @Test func spellingReviewWithComposedText() throws {
        let editor = sample()
        let id = "c"
        editor.edit("Test") { try $0.map.modify(id) { $0.title = "🌤️ test speling" } }
        let before = editor.document.file
        let undo = UndoManager()
        editor.undo = undo
        undo.groupsByEvent = false
        let check = SpellingReview(editor: editor) { title, offset in
            let string = title as NSString
            let range = string.range(
                of: "speling", options: [], range: NSRange(location: offset, length: string.length - offset))
            return range.location == NSNotFound ? nil : (range, ["spelling"])
        }
        check.advance()
        #expect(check.current?.word == "speling" && check.replacement == "spelling" && editor.primary == id)
        #expect(editor.document.file == before)
        undo.beginUndoGrouping()
        check.correct()
        undo.endUndoGrouping()
        #expect(editor.current?.title == "🌤️ test spelling" && check.current == nil)
        check.close()
        #expect(editor.scene?.regions[id] == nil)
        undo.undo()
        editor.synchronize()
        #expect(editor.document.file == before)
    }
}
