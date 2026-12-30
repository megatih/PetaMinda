import AppKit
import Foundation
import MindaCore
import Testing

@testable import PetaMinda

@MainActor struct HistoryStorageTests {
    private func file(count: Int = 999) -> MapFile {
        var map = MindMap(title: "Planting calendar", id: "root")
        for i in 1..<count {
            map.ideas.append(Idea(id: String(i), parent: "root", title: "Day \(i)"))
        }
        return MapFile(map: map, resources: ["june": Data([1, 2, 3])])
    }

    @Test func unchangedPagesAndIndependentRecovery() throws {
        let start = file()
        var first: UndoSnapshot? = UndoSnapshot(start, sharing: nil)
        weak let old = first
        var modified = start
        let step = UndoSnapshot.capacity
        for i in [0, step - 1, step, start.map.ideas.count - 1] {
            modified.map.ideas[i].content.note = MapNote("Review")
        }
        modified.resources["june"] = Data([4])
        let second = UndoSnapshot(modified, sharing: first)
        #expect(first?.file == start)
        #expect(second.file == modified)
        let shared = zip(first!.pages, second.pages).filter { $0 === $1 }
        #expect(shared.count == second.pages.count - 3)
        first = nil
        #expect(old == nil)
        var shuffled = modified
        shuffled.map.ideas.swapAt(0, step + 1)
        shuffled.map.ideas.insert(Idea(parent: "root", title: "June"), at: step + 2)
        let third = UndoSnapshot(shuffled, sharing: second)
        #expect(third.file == shuffled)
        #expect(second.file == modified)
        let tiny = file(count: 2)
        let little = UndoSnapshot(tiny, sharing: third)
        #expect(little.pages.isEmpty && little.file == tiny)
    }

    @Test func groupedEditsAndDiscardedFuture() throws {
        let start = file()
        let doc = MapDocument(start)
        let history = UndoManager()
        history.groupsByEvent = false
        var states = [start]
        for i in 1...9 {
            history.beginUndoGrouping()
            try doc.edit("Reorder", undo: history) { $0.map.ideas.swapAt(i, 900 - i) }
            try doc.edit("Day \(i)", undo: history) { file in
                file.map.ideas[i].title = "New \(i)"
                file.resources["june"] = Data([UInt8(i)])
                if i == 5 { file.map.ideas.removeLast() }
                if i == 6 { file.map.ideas.insert(Idea(parent: "root", title: "July"), at: 42) }
            }
            history.endUndoGrouping()
            states.append(doc.file)
        }
        for i in (1...9).reversed() {
            #expect(history.undoActionName == "Day \(i)")
            history.undo()
            #expect(doc.file == states[i - 1])
        }
        #expect(!history.canUndo)
        for i in 1...9 {
            history.redo()
            #expect(doc.file == states[i])
        }
        history.undo()
        history.beginUndoGrouping()
        try doc.edit("Next", undo: history) { $0.map.ideas[0].title = "Next year" }
        history.endUndoGrouping()
        #expect(!history.canRedo)
        history.undo()
        #expect(doc.file == states[8])
        weak let record = doc.recentUndo
        #expect(record != nil)
        history.removeAllActions()
        #expect(record == nil)
    }

    @Test func replacedFileRejectsEarlierUndo() async throws {
        let doc = MapDocument(file(count: 270))
        let otherWindow = UndoManager()
        otherWindow.groupsByEvent = false
        otherWindow.beginUndoGrouping()
        try doc.edit("Title", undo: otherWindow) { $0.map.ideas[21].title = "New" }
        otherWindow.endUndoGrouping()
        let loaded = file(count: 540)
        try await doc.apply(snapshot: .plain(loaded), previous: nil)
        otherWindow.undo()
        #expect(doc.file == loaded)
    }
}
