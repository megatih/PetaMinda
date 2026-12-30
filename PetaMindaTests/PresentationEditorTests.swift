import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct PresentationEditorTests {
    @Test func previewAndSelection() throws {
        let editor = WorkspaceTests().sample()
        let original = editor.document.file
        editor.changeWorkspace(.presentation)
        let show = editor.presentation
        let proposal = try #require(show.deck)
        #expect(show.suggested && proposal.slides.count == 5 && show.index == 0)
        #expect(show.title(at: 0) == "Overview")
        editor.jumpToSlide(2)
        #expect(editor.primary == "a" && show.title(at: 2) == "Arrival")
        editor.splitWorkspace(.beside)
        editor.activate(.map)
        editor.select("c")
        #expect(show.index == 3 && show.current?.targets == ["c"])
        #expect(editor.document.file == original && editor.document.revision == 0)
        editor.activate(.presentation)
        editor.saveSuggestedDeck()
        let id = try #require(editor.document.file.map.deck()?.id)
        #expect(!show.suggested && show.deck?.id == id)
        let first = editor.document.file
        editor.renameDeck("Riverside")
        #expect(editor.document.file.map.deck()?.name == "Riverside")
        editor.renameDeck(" ")
        #expect(editor.issue != nil && show.deck?.name == "Riverside")
        editor.duplicateDeck("Copy")
        let other = try #require(show.deck?.id)
        #expect(other != id && show.deck?.name == "Copy" && show.deck?.slides.count == 5)
        editor.makeDefaultDeck()
        #expect(editor.document.file.map.deck()?.id == other)
        editor.chooseDeck(id)
        editor.deleteDeck()
        #expect(editor.document.file.map.presentations.decks.count == 1 && show.deck?.id == other)
        editor.deleteDeck()
        #expect(show.suggested && editor.document.file == original)
        editor.createDeck("Blank", preset: .quick, empty: true)
        #expect(show.deck?.slides.isEmpty == true && show.scene == nil)
        editor.addSlides(.overview)
        #expect(show.current?.overview == true && show.scene != nil)
        editor.endSplit()
        editor.changeWorkspace(.map)
        #expect(show.scene == nil && first.map.deck() != nil)
    }

    @Test func groupsAndHistory() throws {
        let editor = WorkspaceTests().sample()
        editor.changeWorkspace(.presentation)
        let show = editor.presentation
        editor.createDeck("Ideas", preset: .lesson, empty: true)
        editor.select("a")
        editor.addSlides(.subtree)
        #expect(show.deck?.slides.flatMap(\.targets) == ["a", "c"])
        editor.select("b")
        editor.addSlides(.ideas)
        #expect(show.current?.targets == ["b"])
        let chosen = try #require(show.deck?.slides.first?.id)
        editor.selectSlides([chosen])
        editor.editSlides("Note") { $0.style.notes = "First stop" }
        #expect(show.scene?.notes(at: 0) == "First stop")
        editor.jumpToSlide(1, extending: true)
        #expect(show.indices == [0, 1])
        let book = UndoManager()
        book.groupsByEvent = false
        editor.undo = book
        let old = editor.document.file
        book.beginUndoGrouping()
        editor.groupSlides()
        book.endUndoGrouping()
        #expect(show.current?.targets == ["a", "c"] && show.deck?.slides.count == 2)
        book.undo()
        editor.synchronize()
        #expect(editor.document.file == old && show.deck?.slides.count == 3)
        book.redo()
        editor.synchronize()
        editor.undo = nil
        editor.jumpToSlide(0)
        editor.ungroupSlides()
        #expect(show.deck?.slides.first?.style.notes == "First stop")
        editor.jumpToSlide(0)
        editor.moveSlides(to: 3)
        #expect(show.current?.targets == ["a"] && show.index == 2)
        editor.removeSlides()
        #expect(show.deck?.slides.count == 2)
        editor.completeSlides(reorder: true)
        #expect(show.deck?.slides.flatMap(\.targets) == ["r", "a", "b", "c"])
        editor.jumpToSlide(1)
        editor.selectRelatedSlides(.descendants)
        #expect(show.indices == [3])
        editor.selectRelatedSlides(.inverse)
        #expect(show.indices == [0, 1, 2])
        editor.selectRelatedSlides(.all)
        #expect(show.indices == [0, 1, 2, 3])
        let document = editor.document.file
        #expect(try NativePackage.decode(NativePackage.encode(document)) == document)
    }

    @Test func soundsAndCompletions() throws {
        let editor = WorkspaceTests().sample()
        editor.changeWorkspace(.presentation)
        let bytes = try AudioTests().silence()
        let value = editor.document.file
        editor.setPresentationMedia(.soundtrack, data: Data([4, 0, 18]), name: "Bad.wav")
        #expect(editor.issue != nil && editor.document.file == value)
        editor.setPresentationMedia(.logo, data: bytes)
        #expect(editor.document.file == value)
        editor.setPresentationMedia(.soundtrack, data: bytes, name: "Bed.wav")
        let show = editor.presentation
        #expect(show.scene?.timeline.clips.first?.name == "Bed.wav")
        editor.setPresentationMedia(.soundtrack, data: nil)
        #expect(show.scene?.timeline.clips.isEmpty == true && editor.document.file.resources.isEmpty)
        editor.embed(bytes, name: "Hello.wav", to: "a", audio: true, seconds: 0.25)
        editor.embed(bytes, name: "Bye.wav", to: "a", audio: true, seconds: 0.25)
        editor.jumpToSlide(2)
        editor.applyDeckSettings("Narrate") { $0.sound = .narration }
        let clips = show.audio
        #expect(clips.map(\.name) == ["Hello.wav", "Bye.wav"])
        let last = try #require(clips.last)
        editor.moveNarration(last.id, by: -1)
        #expect(show.scene?.timeline.clips.first?.name == "Bye.wav")
        editor.muteNarration(last.id, muted: true)
        #expect(show.scene?.timeline.clips.map(\.name) == ["Hello.wav"])
        editor.muteNarration(last.id, muted: false)
        #expect(show.scene?.timeline.clips.count == 2)
        editor.createDeck("On open", preset: .standard, empty: true)
        editor.applyDeckSettings("Add missing") { $0.automaticOnOpen = true }
        #expect(show.count == 0)
        let written = editor.document.file
        let reopened = EditorSession(document: MapDocument(written))
        reopened.changeWorkspace(.presentation)
        reopened.chooseDeck(try #require(show.deck?.id))
        #expect(reopened.presentation.count == 4 && reopened.document.file == written)
        reopened.jumpToSlide(3)
        reopened.moveSlidesToPosition(2)
        #expect(reopened.presentation.index == 1 && reopened.presentation.current?.targets == ["b"])
        reopened.jumpToSlide(3)
        reopened.jumpToSlide(2, extending: true)
        reopened.moveSlidesToPosition(1)
        #expect(reopened.presentation.indices == [0, 1])
    }

    @Test func changedTitleAndFrame() throws {
        let editor = WorkspaceTests().sample()
        // The test document initially has all its ideas at the same point.
        editor.arrange()
        editor.changeWorkspace(.presentation)
        editor.jumpToSlide(2)
        #expect(editor.scene?.labelBounds["a"]?.isEmpty == false)
        let pane = editor.presentation
        let a = try #require(pane.scene).png(index: 2, size: CGSize(width: 400, height: 250))
        editor.editSelection("Rename") { $0.title = "Meeting point" }
        #expect(pane.title(at: 2) == "Meeting point" && pane.suggested)
        editor.jumpToSlide(2)
        let b = try #require(pane.scene).png(index: 2, size: CGSize(width: 400, height: 250))
        #expect(a != b)
        editor.editSlides("Frame") { $0.style.camera.rotation = 45 }
        let c = try #require(pane.scene).png(index: 2, size: CGSize(width: 400, height: 250))
        #expect(b != c)
        editor.applyDeckSettings("Cumulative") { $0.visibility = .cumulative }
        #expect(pane.scene?.content(at: 2) == ["r", "a"])
        editor.select("a")
        editor.delete()
        #expect(pane.deck?.slides.flatMap(\.targets) == ["r", "b"])
    }
}
