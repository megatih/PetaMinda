import AppKit
import Foundation
import MindaCore
import MindaFiles
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct LibrarySessionTests {
    let base = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    @Test func saveAndInsert() async throws {
        defer { try? FileManager.default.removeItem(at: base) }
        let library = LibrarySession(store: MapLibrary(at: base))
        let file = try Starter.rail()
        let editor = EditorSession(document: MapDocument(file))
        let undo = UndoManager()
        undo.groupsByEvent = false
        editor.undo = undo
        editor.select(file.map.ideas[1].id)
        let transfer = LibrarySelection(editor)
        let capture = try await transfer.capture(.part, editor: editor)
        let saved = try await library.add(capture, label: LibraryLabel("Day trip"))
        #expect(saved.name == "Day trip" && !saved.locked)
        let copy = try await library.store.open(saved.id)
        #expect(copy.file.map.ideas.count == 4)
        let a = try await library.image(saved)
        let b = try await library.image(saved)
        #expect(a != nil && a === b)
        undo.beginUndoGrouping()
        try transfer.insert(copy, as: .branch, editor: editor)
        undo.endUndoGrouping()
        #expect(editor.document.file.map.ideas.count == 29)
        undo.undo()
        #expect(editor.document.file == file)
        undo.redo()
        #expect(editor.document.file.map.ideas.count == 29)
        #expect(throws: LocalIssue.stale) { try transfer.insert(copy, as: .branch, editor: editor) }
        try await library.update(.favorite(saved.id, true))
        #expect(library.index.results(.favorites, query: "trip").map(\.id) == [saved.id])
        let second = LibrarySession(store: library.store)
        await #expect(throws: LibraryError.stale) { try await second.update(.trash(saved.id, true)) }
        #expect(second.index == library.index)
        try await second.update(.trash(saved.id, true))
        try await library.reload()
        #expect(library.index.results(.trash, query: "").count == 1)
    }
    @Test func protectionAndPhotos() async throws {
        defer { try? FileManager.default.removeItem(at: base) }
        let store = LibrarySession(store: MapLibrary(at: base))
        let doc = MapDocument(try Starter.rail(), key: try DocumentKey(password: "testing my library"))
        let editor = EditorSession(document: doc)
        let selection = LibrarySelection(editor)
        let first = try await store.add(
            selection.capture(.template, editor: editor), label: LibraryLabel("My sample"))
        #expect(first.locked && first.kind == .template)
        #expect(try await store.image(first) == nil)
        let copy = try await store.store.open(first.id, password: "testing my library")
        #expect(copy.key != nil && copy.file.map.ideas.count == 25)
        let data = try MapImage.encode(#require(MapMarker.star.image(side: 128)))
        let art = try await store.add(LibraryCapture(image: data), label: LibraryLabel("Star"))
        let photo = try await store.store.open(art.id)
        for use in [LibraryPlacement.attach, .central, .background, .floating] {
            try LibrarySelection(editor).insert(photo, as: use, editor: editor)
        }
        #expect(doc.file.map.backdrop?.key == doc.file.map.ideas[0].imageKey)
        #expect(doc.file.map.pictures.count == 2)
        #expect(doc.file.resources.values.contains(data))
    }

    @Test func previewAndFinish() async throws {
        var form = GuidedMap(.topic)
        let first = try await GuidePreview.prepare(form)
        #expect(first.image.width > 0 && !first.canFinish)
        form.title = "A spring walk"
        form.pages[0].text = "Trees\n  Oak\nBirds"
        let next = try await GuidePreview.prepare(form)
        #expect(next.canFinish && next.file.map.ideas.count == 4 && next.request == form)
        let previous = next.file
        form.title = "Another walk"
        #expect(previous.map.title != form.title)
    }
}
