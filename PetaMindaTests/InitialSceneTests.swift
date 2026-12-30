import AppKit
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Observation
import SwiftUI
import Synchronization
import Testing

@testable import PetaMinda

@MainActor struct InitialSceneTests {
    @Test func reconstruction() throws {
        let doc = MapDocument()
        let notified = Mutex(false)
        _ = withObservationTracking {
            ContentView(document: doc)
        } onChange: {
            notified.withLock { $0 = true }
        }
        try doc.edit("Rename", undo: nil) { $0.map.ideas[0].title = "Daybreak" }
        let read = notified.withLock { $0 }
        #expect(!read)
    }

    private func document(count: Int = 460) -> MapDocument {
        var map = MindMap(title: "Harbor", id: "center")
        for i in 1..<count {
            map.ideas.append(
                Idea(
                    id: String(i), parent: "center", title: "Port \(i)",
                    position: CGPoint(x: 230, y: i * 70 - 100)))
        }
        return MapDocument(MapFile(map: map))
    }

    @Test func drawAndEdit() async throws {
        for count in [1, 460] {
            let doc = document(count: count)
            let editor = try await InitialScene(document: doc).open()
            editor.resize(CGSize(width: 920, height: 560))
            try #require(editor.scene?.regions.count == count)
            #expect(editor.primary == "center")
            #expect(editor.hasCurrentRevision)
            let scene = try #require(editor.scene)
            #expect(editor.camera.view(scene.bounds).width <= 920)
            #expect(editor.camera.view(scene.bounds).height <= 560)
            editor.rename()
            editor.commit("The Port")
            #expect(doc.file.map.title == "The Port")
            #expect(editor.hasCurrentRevision)
        }
    }

    @Test func canceledAndStale() async throws {
        let doc = document()
        let request = InitialScene(document: doc)
        let task = Task { try await request.open() }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        try doc.edit("Update", undo: nil) { $0.map.ideas[0].title = "Ocean" }
        await #expect(throws: LocalIssue.stale) { try await request.open() }
        await #expect(throws: LocalIssue.stale) {
            try await InitialScene(document: MapDocument(awaitingRead: true)).open()
        }
        let password = "Local editor test"
        try await doc.changeProtection(new: password, confirmation: password, revision: doc.revision) {}
        try await doc.lock(undo: nil)
        await #expect(throws: LocalIssue.stale) { try await InitialScene(document: doc).open() }
    }
}
