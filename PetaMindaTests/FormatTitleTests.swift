import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import Testing
@testable import PetaMinda

@MainActor
struct FormatTitleTests {
    private func sample() throws -> (EditorSession, IdeaID) {
        var map = MindMap(title: "Field", id: "r")
        let a = try map.add(to: "r", title: "Track 2")
        var first = LabelRun("Track ", style: map.ideas[1].style)
        first.family = "Georgia"
        first.color = "#346311"
        first.size = 18
        var last = first
        last.text = "2"
        last.italic = true
        last.bold = false
        last.family = "Menlo"
        last.size = 12
        map.ideas[1].labelRuns = [first, last]
        let b = try map.add(to: a, title: "Unrelated")
        try map.modify(b) { $0.style.underline = true }
        let session = EditorSession(document: MapDocument(MapFile(map: map)))
        session.select("r")
        session.select(a, extending: true)
        session.mapKeyFocus = true
        return (session, a)
    }

    @Test func emphasisSizeAndHistory() throws {
        let (editor, id) = try sample()
        let before = editor.document.file
        let history = UndoManager()
        history.groupsByEvent = false
        editor.undo = history
        #expect(!editor.isSet(.bold))
        history.beginUndoGrouping()
        editor.formatTitles(.bold)
        history.endUndoGrouping()
        #expect(editor.isSet(.bold))
        let after = editor.document.file
        history.undo()
        editor.synchronize()
        #expect(editor.document.file == before && !history.canUndo)
        history.redo()
        editor.synchronize()
        #expect(editor.document.file == after)
        editor.undo = nil
        editor.formatTitles(.larger)
        editor.formatTitles(.underline)
        let changed = editor.document.file
        let runs = try #require(changed.map.idea(id)?.styledTitle)
        #expect(runs.map(\.text) == ["Track ", "2"])
        #expect(runs.map(\.family) == ["Georgia", "Menlo"])
        #expect(runs.map(\.bold) == [true, true])
        #expect(runs.map(\.italic) == [false, true])
        #expect(runs.map(\.size) == [19, 13])
        #expect(runs.map(\.underline) == [true, true])
        #expect(runs[0].color == "#346311")
        #expect(changed.map.ideas[0].style.fontSize == 25 && changed.map.ideas[0].style.underline)
        #expect(changed.map.ideas.last == before.map.ideas.last)
        #expect(try NativePackage.decode(MapDocument.package(changed)) == changed)
        editor.formatTitles(.italic)
        editor.formatTitles(.smaller)
        editor.formatTitles(.bold)
        #expect(editor.isSet(.italic))
        #expect(!editor.isSet(.bold))
        #expect(editor.current?.styledTitle?.map(\.size) == [18, 12])
    }

    @Test func textInputAndLimits() throws {
        let (editor, _) = try sample()
        let before = editor.document.file
        editor.mapKeyFocus = false
        editor.formatTitles(.italic)
        #expect(!editor.canFormatTitles)
        editor.mapKeyFocus = true
        editor.rename()
        editor.formatTitles(.bold)
        #expect(!editor.canFormatTitles)
        editor.cancel()
        #expect(editor.document.file == before)
        editor.editSelection("Size") { $0.formatTitle { $0.fontSize = 240 } }
        let revision = editor.document.revision
        editor.formatTitles(.larger)
        #expect(editor.document.revision == revision)
        editor.editSelection("Size") { $0.formatTitle { $0.fontSize = 6 } }
        editor.formatTitles(.smaller)
        #expect(editor.current?.style.fontSize == 6)
        editor.select(nil)
        #expect(!editor.canFormatTitles)
    }

    @Test func restoreDesignToSelection() throws {
        let (editor, id) = try sample()
        var design = MapDesign()
        design.type.headingSize = 33
        design.type.heading = "Georgia"
        design.type.italicHeading = false
        design.colors.branches = ["#154911"]
        editor.edit("Design") { try $0.map.apply(design) }
        editor.select(id)
        editor.editSelection("Custom") {
            $0.style.ink = "#845723"
            $0.style.variant = "upper_case"
            $0.attributes["caseOverride"] = "true"
            $0.branchFinish = .pencil
            $0.style.layer = 3
            $0.pinned = true
            $0.formatTitle {
                $0.underline = true; $0.fontSize = 26; $0.italic = true
            }
        }
        let before = editor.document.file.map
        editor.formatTitles(.restore)
        let changed = editor.document.file.map
        let idea = try #require(changed.idea(id))
        #expect(changed.ideas.first == before.ideas.first && changed.ideas.last == before.ideas.last)
        #expect(idea.position == before.idea(id)?.position)
        #expect(idea.title == "Track 2" && idea.pinned && idea.style.layer == 3)
        #expect(idea.style.ink == "#154911" && idea.style.fontFamily == "Georgia")
        #expect(!idea.style.underline && !idea.style.italic && idea.style.variant == "normal")
        #expect(idea.branchFinish == .plain)
        #expect(idea.style.fontSize == 33)
        #expect(idea.styledTitle?.allSatisfy { $0.size == 33 && !$0.italic && !$0.underline } == true)
        let fresh = EditorSession(document: MapDocument(MapFile()))
        fresh.mapKeyFocus = true
        let initial = fresh.current?.style
        fresh.formatTitles(.larger)
        fresh.formatTitles(.underline)
        fresh.formatTitles(.restore)
        #expect(fresh.current?.style == initial)
    }
}
