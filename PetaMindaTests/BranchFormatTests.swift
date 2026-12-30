import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
struct BranchFormatTests {
    @Test func commandValidationDuringReplacement() async throws {
        var map = MindMap(title: "Cliffs", id: "coast")
        let last = try map.add(to: "coast", title: "Tide")
        let doc = MapDocument(MapFile(map: map))
        let editor = EditorSession(document: doc)
        editor.select(last)
        #expect(editor.finishTargets == [last])
        editor.rename()
        #expect(editor.finishTargets.isEmpty)
        editor.cancel()
        editor.locking = true
        #expect(!editor.ready && !editor.canDelete && !editor.canPrint)
        editor.locking = false

        try await doc.apply(snapshot: .plain(MapFile()), previous: nil)
        try #require(!editor.ready)
        #expect(editor.finishTargets.isEmpty && !editor.canDelete && !editor.canSplice)
        editor.showBranchArt()
        #expect(editor.branchChoice == nil)
        editor.synchronize()
        #expect(editor.finishTargets.isEmpty)

        try await doc.apply(snapshot: .plain(MapFile(map: map)), previous: nil)
        let phrase = "Spring route for local testing"
        try await doc.changeProtection(new: phrase, confirmation: phrase, revision: doc.revision) {}
        editor.synchronize()
        editor.select(last)
        try await doc.lock(undo: nil)
        try #require(!editor.ready)
        #expect(editor.finishTargets.isEmpty && !editor.canDelete && !editor.canPrint)
        editor.setFinish(.plain, on: [last])
        #expect(editor.issue == nil)
        try await doc.unlock(phrase)
        editor.synchronize()
        #expect(editor.finishTargets == [last])
    }

    @Test func ninthLevel() throws {
        var map = MindMap(title: "Depth", id: "0")
        for level in 1...11 {
            map.ideas.append(
                Idea(
                    id: String(level), parent: String(level - 1), title: "Level \(level)",
                    position: CGPoint(x: 183 * level, y: 0)))
        }
        let session = EditorSession(document: MapDocument(MapFile(map: map)))
        let undo = UndoManager()
        undo.groupsByEvent = false
        session.undo = undo
        let levels = TreeOptionsMenu.levels
        #expect(Array(levels) == Array(1...9))
        session.select("11")
        undo.beginUndoGrouping()
        session.foldAll(to: levels.upperBound)
        undo.endUndoGrouping()
        let shown = try #require(session.scene?.layout.index.visible)
        #expect(shown == (0...9).map { String($0) })
        #expect(session.selection.allSatisfy(shown.contains))
        #expect(session.document.revision > 0)
        undo.undo()
        session.synchronize()
        #expect(session.document.file.map == map)
        undo.redo()
        session.synchronize()
        #expect(session.scene?.layout.index.visible == shown)
        session.undo = nil
        session.foldAll(to: nil)
        #expect(session.scene?.layout.index.visible.count == 12)
    }

    @Test func decorateOnlyIncomingEdges() throws {
        var map = MindMap(title: "Document", id: "r")
        let a = try map.add(to: "r", title: "Left")
        let b = try map.add(to: "r", title: "Right")
        let session = EditorSession(document: MapDocument(MapFile(map: map)))
        let history = UndoManager()
        history.groupsByEvent = false
        session.undo = history
        session.select("r")
        #expect(session.finishTargets.isEmpty)
        session.select(a, extending: true)
        let first = session.finishTargets
        #expect(first == [a])
        session.select(b, extending: true)
        session.setFinish(.lattice, on: first)
        #expect(session.document.file.map == map && !history.canUndo)
        history.beginUndoGrouping()
        session.setFinish(.lightning, on: [a, b])
        history.endUndoGrouping()
        #expect(session.document.file.map.ideas.map(\.branchFinish) == [.plain, .lightning, .lightning])
        #expect(history.canUndo)
        history.undo()
        session.synchronize()
        #expect(session.document.file.map == map)
        history.redo()
        session.synchronize()
        session.undo = nil
        session.select(a)
        session.rename()
        session.setFinish(.pencil, on: [a])
        session.cancel()
        #expect(session.current?.branchFinish == .lightning)
        session.setFinish(.plain, on: [a])
        #expect(session.current?.branchFinish == .plain)
        #expect(session.document.file.map.idea(b)?.branchFinish == .lightning)
    }
}
