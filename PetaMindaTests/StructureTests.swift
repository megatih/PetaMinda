import AppKit
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import MindaFiles
import Testing
@testable import PetaMinda

@MainActor
struct StructureTests {
    private func editor() throws -> EditorSession {
        var map = MindMap(title: "Study", id: "r")
        map.ideas += [
            Idea(id: "a", parent: "r", title: "First", position: CGPoint(x: 245, y: -42)),
            Idea(id: "b", parent: "r", title: "Second", position: CGPoint(x: 266, y: 60)),
            Idea(id: "c", parent: "a", title: "Detail", position: CGPoint(x: 450, y: 10)),
        ]
        let editor = EditorSession(document: MapDocument(MapFile(map: map)))
        editor.select("a")
        return editor
    }

    @Test func canvasInsertion() throws {
        let e = try editor()
        let before = e.document.file
        for (tab, flags, kind, place) in [
            (true, NSEvent.ModifierFlags.option, IdeaKind.box, 1),
            (false, [], .branch, 1), (false, [.shift], .branch, 0),
            (false, [.option], .box, 1), (false, [.option, .shift], .box, 0),
        ] {
            e.insertFromCanvas(tab: tab, modifiers: flags)
            let idea = try #require(e.current)
            #expect(idea.kind == kind)
            #expect(idea.parent == (tab ? "a" : "r"))
            #expect(try e.displayFile.map.index().siblings(of: idea.id)[place] == idea.id)
            e.cancel()
            #expect(e.document.file == before && e.primary == "a")
        }
        e.insert()
        e.commit("  ", addingChild: true)
        #expect(e.draft == nil && e.primary == "a" && e.document.file == before)
        e.insert()
        try e.document.edit("External", undo: nil) { $0.map.ideas[0].title = "New" }
        e.commit("Stale", addingChild: true)
        #expect(e.document.file.map.title == "New" && e.draft == nil)
        e.select("a")
        e.rename()
        e.commit("日本の森", addingChild: true)
        #expect(e.document.file.map.idea("a")?.title == "日本の森")
        #expect(e.draft != nil && e.current?.parent == "a")
        e.commit("Forest")
        #expect(e.document.file.map.ideas.count == before.map.ideas.count + 1)
        #expect(e.issue == nil)
    }

    @Test func japaneseFieldEditor() async throws {
        let window = PlanningCanvasTests().window()
        defer { window.close() }
        let host = try #require(window.contentView)
        let session = try editor()
        let title = InlineTitle(in: host, editor: session)
        let original = session.document.file
        let area = CGRect(x: 100, y: 100, width: 240, height: 36)
        let current = NSRange(location: NSNotFound, length: 0)
        for cancel in [true, false] {
            session.rename()
            title.refresh(session.draft, in: area, scale: 1)
            let field = try #require(host.subviews.compactMap { $0 as? NSTextField }.first)
            let clock = ContinuousClock()
            let stop = clock.now + .seconds(3)
            while field.currentEditor() == nil && clock.now < stop {
                try await Task.sleep(for: .milliseconds(10))
            }
            let view = try #require(field.currentEditor() as? NSTextView)
            view.selectAll(nil)
            for text in ["にほんのもり", "日本の森"] {
                let end = NSRange(location: text.utf16.count, length: 0)
                view.setMarkedText(text, selectedRange: end, replacementRange: current)
                #expect(view.hasMarkedText() && view.string == text)
                #expect(view.markedRange() == NSRange(location: 0, length: text.utf16.count))
                title.refresh(session.draft, in: area.offsetBy(dx: 12, dy: 0), scale: 1)
                #expect(field.currentEditor() === view && session.primary == "a")
                #expect(session.document.file == original)
            }
            view.insertText("日本の森", replacementRange: current)
            #expect(!view.hasMarkedText() && view.string == "日本の森")
            #expect(session.document.file == original)
            #expect(field.currentEditor() === view && session.document.file == original)
            let action = cancel ? #selector(NSResponder.cancelOperation(_:)) : #selector(NSResponder.insertNewline(_:))
            try #require(title.control(field, textView: view, doCommandBy: action))
            #expect(!title.editing && session.draft == nil)
            if cancel { #expect(session.document.file == original) }
        }
        let saved = try NativePackage.decode(NativePackage.encode(session.document.file))
        #expect(saved.map.idea("a")?.title == "日本の森")
        let copy = try IMXReader.read(IMXWriter.write(saved).data)
        #expect(copy.map.idea("a")?.title == "日本の森")
    }

    @Test func freeStandingIdeas() throws {
        let e = try editor()
        e.writeNote(MapNote([NoteSpan("History")]), to: "a")
        e.setSelection(["a", "c"])
        let source = e.document.file
        let history = UndoManager()
        history.groupsByEvent = false
        e.undo = history
        #expect(e.canDetach(as: .central) && e.canDetach(as: .floating))
        history.beginUndoGrouping()
        e.detach(as: .floating)
        history.endUndoGrouping()
        let text = e.document.file.map
        #expect(text.idea("a")?.parent == nil && text.idea("a")?.kind == .floating)
        #expect(text.idea("a")?.content.note?.text == "History")
        #expect(text.idea("c")?.parent == "a")
        #expect(history.undoActionName == "Make Floating Text")
        history.undo()
        e.synchronize()
        #expect(e.document.file == source)
        history.redo()
        e.synchronize()
        e.undo = nil
        e.select("a")
        #expect(!e.canDetach(as: .floating) && e.canDetach(as: .central))
        e.detach()
        #expect(e.current?.kind == .central)
        e.select("b", extending: true)
        e.attachToPrimary()
        #expect(e.current?.parent == "b" && e.current?.kind == .box)
        let original = e.document.file
        e.duplicate(asCenter: true)
        let new = try #require(e.current)
        #expect(new.id != "a" && new.kind == .central && new.parent == nil)
        #expect(new.title == "First" && new.content.note?.text == "History")
        #expect(e.document.file.map.idea("a") == original.map.idea("a"))
        let tree = try e.document.file.map.index()
        let child = try #require(tree.children[new.id]?.first)
        #expect(child != "c" && e.document.file.map.idea(child)?.title == "Detail")
        #expect(try NativePackage.decode(MapDocument.package(e.document.file)) == e.document.file)
        e.edit("Symbol") { file in _ = try file.map.addFlow(.decision, at: CGPoint(x: 280, y: -240)) }
        e.select(e.document.file.map.ideas.last!.id)
        #expect(!e.canDetach(as: .central) && !e.canDetach(as: .floating))
        e.detach(as: .floating)
        #expect(e.current?.kind == .flow && e.issue == nil)
    }

    @Test func contextAndHistory() throws {
        let editor = try editor()
        let history = UndoManager()
        history.groupsByEvent = false
        editor.undo = history
        let initial = editor.document.file
        editor.insert(.above, kind: .box)
        #expect(editor.draft != nil && editor.document.file == initial)
        editor.cancel()
        #expect(!history.canUndo && editor.primary == "a")
        history.beginUndoGrouping()
        editor.insert(.above, kind: .box)
        editor.commit("Phase")
        history.endUndoGrouping()
        #expect(history.undoActionName == "Insert Parent")
        #expect(editor.document.file.map.idea("a")?.parent == editor.primary)
        history.undo()
        editor.synchronize()
        #expect(editor.document.file == initial)
        history.redo()
        editor.synchronize()
        editor.undo = nil
        editor.select("a")
        editor.indent(out: true)
        #expect(editor.current?.parent == "r")
        editor.indent(out: false)
        #expect(editor.document.file.map.idea(editor.current?.parent ?? "")?.title == "Phase")
        editor.moveHere(["a"], to: "b")
        #expect(editor.current?.parent == "b")
        editor.moveHere(["b"], to: "c")
        #expect(editor.issue != nil && editor.document.file.map.idea("b")?.parent == "r")
        editor.issue = nil
        editor.select("a")
        editor.detach()
        #expect(editor.current?.kind == .central)
        editor.select("b", extending: true)
        editor.attachToPrimary()
        #expect(editor.document.file.map.idea("a")?.parent == "b")
        editor.select("a")
        editor.deleteKeepingChildren()
        #expect(editor.document.file.map.idea("c")?.parent == "b")
        let reopened = try NativePackage.decode(MapDocument.package(editor.document.file))
        #expect(reopened == editor.document.file && editor.issue == nil)
    }

    @Test func navigationAndFocus() throws {
        let editor = try editor()
        let original = editor.document.file
        editor.focusSelection()
        #expect(editor.focusID == "a" && editor.scene?.regions["b"] == nil)
        editor.select(.descendants)
        #expect(editor.selection == ["c"])
        editor.showMap()
        #expect(editor.document.file == original)
        editor.select(.ancestors)
        #expect(Set(editor.selection) == ["a", "r"])
        editor.select(.inverse)
        #expect(Set(editor.selection) == ["b", "c"])
        editor.select("a")
        editor.pin(true, scope: .subtree)
        #expect(editor.document.file.map.idea("c")?.pinned == true)
        editor.pin(false, scope: .subtree)
        editor.hideSelection()
        #expect(editor.scene?.regions["a"] == nil && editor.primary == "r")
        editor.showAll()
        editor.select("a")
        editor.foldAll(to: 1)
        #expect(editor.scene?.regions["c"] == nil)
        editor.foldAll(to: nil)
        editor.select("a")
        editor.reorder(1)
        #expect(editor.scene?.layout.index.children["r"] == ["b", "a"])
        editor.select("b", extending: true)
        editor.swap()
        #expect(editor.scene?.layout.index.children["r"] == ["a", "b"])
        editor.convert(.box)
        #expect(editor.current?.kind == .box)
        editor.createRoot(.floating, at: .zero)
        editor.cancel()
        #expect(editor.selection.count == 2)
        editor.createRoot(.central, at: CGPoint(x: 800, y: 0))
        editor.commit("New")
        #expect(editor.current?.title == "New")
        #expect(editor.issue == nil)
    }

    @Test func pasteboardAndDuplicate() throws {
        let editor = try editor()
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        #expect(editor.copy(to: board))
        #expect(board.string(forType: .string) == "First\n\tDetail")
        editor.select("b")
        editor.paste(from: board)
        let id = try #require(editor.primary)
        #expect(editor.current?.parent == "b" && id != "a")
        #expect(editor.current?.title == "First")
        editor.duplicate()
        #expect(editor.primary != id && editor.current?.parent == "b")
        let count = editor.document.file.map.ideas.count
        editor.cut(to: board)
        #expect(editor.document.file.map.ideas.count == count - 2)
        editor.select("b")
        editor.paste(from: board, mode: .text)
        #expect(editor.document.file.map.ideas.count == count)
        editor.editSelection("Change Weight") {
            $0.style.fontSize = 36; $0.branchFinish = .road
        }
        #expect(editor.copy(to: board, subtrees: false))
        editor.select("a")
        editor.paste(from: board, mode: .style)
        #expect(editor.current?.style.fontSize == 36 && editor.current?.title == "First")
        #expect(editor.current?.branchFinish == .road)
        board.clearContents()
        board.setString("Morning\n\tTea", forType: .string)
        editor.paste(from: board)
        #expect(editor.current?.title == "Morning")
        let file = editor.document.file
        board.clearContents()
        board.setData(Data([17]), forType: .mapFragment)
        editor.paste(from: board)
        #expect(editor.document.file == file && editor.issue != nil)
    }

    @Test func dragScopeAndTarget() throws {
        let e = try editor()
        let other = try editor()
        let transfer = e.transfer("a")
        #expect(!other.accept([transfer], on: "b"))
        #expect(!e.accept([transfer], on: "a"))
        #expect(!e.accept([transfer], on: "c"))
        #expect(e.document.revision == 0)
        #expect(e.accept([transfer], on: "b"))
        #expect(e.document.file.map.idea("a")?.parent == "b")
        #expect(e.document.file.map.idea("a")!.position.x > e.document.file.map.idea("b")!.position.x + 130)
        #expect(!e.accept([transfer], on: "r"))
        #expect(e.document.revision == 1)
        e.select("c", extending: true)
        let both = e.transfer("c")
        #expect(both.ids == ["a", "c"])
        #expect(e.accept([both], on: "r"))
        #expect(e.document.file.map.idea("a")?.parent == "r")
        #expect(e.document.file.map.idea("c")?.parent == "a")
    }

    @Test func dropBetweenPeersAndRoots() throws {
        let editor = try editor()
        #expect(editor.accept([editor.transfer("b")], on: "r", at: 0))
        #expect(editor.scene?.layout.index.children["r"] == ["b", "a"])
        #expect(editor.accept([editor.transfer("b")], on: "r", at: 2))
        #expect(editor.scene?.layout.index.children["r"] == ["a", "b"])
        #expect(editor.accept([editor.transfer("c")], on: "r", at: 1))
        #expect(editor.scene?.layout.index.children["r"] == ["a", "c", "b"])
        #expect(!editor.accept([], on: "a"))
    }

    @Test func staleDraftCannotMutatePasteboard() throws {
        let editor = try editor()
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("Keep", forType: .string)
        let value = editor.document.file
        editor.insert(.below)
        editor.cut(to: board)
        editor.paste(from: board)
        editor.duplicate()
        editor.cancel()
        #expect(editor.document.file == value && board.string(forType: .string) == "Keep")
        editor.select("r")
        editor.cut(to: board)
        #expect(board.string(forType: .string) == "Keep")
    }
}
