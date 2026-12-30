import AppKit
import MindaCore
import MindaGeometry
import MindaFiles
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct SlideSourceTests {
    func sample() -> EditorSession {
        var map = MindMap(title: "Station", id: "r")
        map.ideas += [
            Idea(id: "a", parent: "r", title: "Arrival", position: CGPoint(x: 320, y: -60)),
            Idea(id: "b", parent: "r", title: "Board", position: CGPoint(x: -250, y: 30)),
            Idea(id: "c", parent: "a", title: "Tickets", position: CGPoint(x: 475, y: -10)),
        ]
        let editor = EditorSession(document: MapDocument(MapFile(map: map)))
        editor.changeWorkspace(.presentation)
        editor.createDeck("Manual", preset: .standard, empty: true)
        return editor
    }

    @Test func privateSelectionAndSubmission() throws {
        let editor = sample()
        let file = editor.document.file
        editor.select("r")
        let picker = try #require(SlideSource(editor))
        picker.move(.right, extending: false)
        #expect(picker.ids == ["a"])
        picker.move(.right, extending: true)
        #expect(picker.ids == ["a", "c"])
        picker.choose(.siblings)
        #expect(picker.ids == ["a", "c", "b"])
        picker.choose(.inverse)
        #expect(picker.ids == ["r"])
        picker.choose(.descendants)
        #expect(picker.ids == ["a", "c", "b"])
        picker.pick("c", extending: true)
        #expect(picker.ids == ["a", "b"])
        #expect(editor.primary == "r" && editor.document.file == file)
        picker.group = true
        #expect(picker.insert(in: editor))
        let deck = try #require(editor.document.file.map.deck())
        #expect(deck.slides.count == 1 && deck.slides.first?.targets == ["a", "b"])
        #expect(!picker.insert(in: editor))
        #expect(editor.document.file.map.deck() == deck)
        let chooser = try #require(SlideSource(editor))
        chooser.pick("b")
        chooser.pick("c", extending: true)
        chooser.position = 1
        let book = UndoManager()
        book.groupsByEvent = false
        editor.undo = book
        book.beginUndoGrouping()
        #expect(chooser.insert(in: editor))
        book.endUndoGrouping()
        #expect(editor.presentation.deck?.slides.map(\.targets) == [["b"], ["c"], ["a", "b"]])
        #expect(editor.presentation.indices == [0, 1])
        let result = editor.document.file
        #expect(try NativePackage.decode(NativePackage.encode(result)) == result)
        book.undo()
        editor.synchronize()
        #expect(editor.document.file.map.deck() == deck)
    }

    @Test func guardsAndReorder() throws {
        let editor = sample()
        let show = editor.presentation
        let picker = try #require(SlideSource(editor))
        picker.choose(.none)
        #expect(!picker.insert(in: editor))
        picker.choose(.all)
        picker.position = 0
        #expect(!picker.insert(in: editor))
        picker.position = 1
        #expect(picker.insert(in: editor))
        editor.jumpToSlide(2)
        editor.editSlides("Notes") { $0.style.notes = "Check the board" }
        let before = show.current
        editor.arrangeSlides(preset: .lesson)
        #expect(show.index == 3 && show.current == before)
        #expect(show.deck?.slides.flatMap(\.targets) == ["r", "a", "b", "c"])
        let hold = try #require(SlideSource(editor))
        editor.createDeck("Another", preset: .standard, empty: true)
        #expect(!hold.insert(in: editor))
        editor.select("a")
        editor.completeGaps(subtree: true)
        #expect(show.deck?.slides.flatMap(\.targets) == ["a", "c"])
        editor.completeGaps(subtree: true)
        #expect(show.count == 2)
        editor.completeGaps()
        #expect(show.deck?.slides.flatMap(\.targets) == ["r", "a", "c", "b"])
        editor.arrangeSlides(preset: .briefing, combine: true)
        #expect(show.deck?.slides.map(\.targets) == [["r"], ["a", "c"], ["b"]])
    }
}
