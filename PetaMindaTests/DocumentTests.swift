import SwiftUI
import Foundation
import MindaCore
import MindaFiles
import Testing
import UniformTypeIdentifiers
@testable import PetaMinda

@MainActor
struct DocumentTests {
    @Test func appFileType() {
        #expect(UTType.petaMinda.conforms(to: .package))
        #expect(UTType.petaMinda.preferredFilenameExtension == "petaminda")
        #expect(MapDocument.readableContentTypes == [.petaMinda])
        #expect(MapDocument.writableContentTypes == [.petaMinda])
    }

    @Test func independentHistoryAndCancellation() throws {
        let document = MapDocument()
        let other = MapDocument()
        let history = UndoManager()
        history.groupsByEvent = false
        let original = document.file
        history.beginUndoGrouping()
        try document.edit("Rename", undo: history) { $0.map.ideas[0].title = "Research" }
        history.endUndoGrouping()
        #expect(document.file.map.title == "Research")
        #expect(other.file.map.title == "Central Idea")
        #expect(history.undoActionName == "Rename")
        history.undo()
        #expect(document.file == original)
        history.redo()
        #expect(document.file.map.title == "Research")
        #expect(throws: MapError.invalidGraph) {
            try document.edit("Invalid", undo: history) { $0.map.ideas.removeAll() }
        }
        #expect(document.file.map.title == "Research")
        #expect(history.undoActionName == "Rename")
    }

    @Test func snapshotReplacement() async throws {
        let first = MapFile(map: MindMap(title: "Map A"))
        let document = MapDocument(first)
        let initial = try await document.snapshot(contentType: .petaMinda)
        let next = MapFile(map: MindMap(title: "Map B"))
        try await document.apply(snapshot: .plain(next), previous: initial)
        #expect(document.file == next)
        let bad = MapFile(map: MindMap(title: "Invalid", id: ""))
        await #expect(throws: MapError.invalidGraph) {
            try await document.apply(snapshot: .plain(bad), previous: nil)
        }
        #expect(document.file == next)
        let native = try initial.wrapper()
        #expect(try NativePackage.decode(native) == first)
    }
}
