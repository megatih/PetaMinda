import AppKit
import Foundation
import MindaCore
import MindaExamples
import MindaFiles
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct IllustrationShelfTests {
    @Test func copiedNotice() throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let topic = try #require(ExampleCatalog.bundled().topics.first { $0.id == "transit" })
        let text = try topic.makeMap().contentCredits.joined(separator: "\n")
        try #require(text.contains("CC BY-SA"))
        #expect(MapCredits.copy(text, to: board))
        #expect(board.string(forType: .string) == text)
    }

    @Test func libraryHasOneOwningEditor() throws {
        let first = WorkspaceTests().sample()
        let second = WorkspaceTests().sample()
        let original = first.document.file
        first.select("b")
        first.openIllustrations(in: .web)
        #expect(first.libraryPanel == nil)
        first.splitWorkspace(.beside)
        first.openIllustrations(in: .web)
        #expect(first.libraryPanel == .illustrations && first.spaces.active == .web)
        #expect(second.libraryPanel == nil)
        #expect(!first.canOpenIllustrations)
        first.libraryPanel = .browse
        first.openIllustrations()
        #expect(first.libraryPanel == .browse)
        first.libraryPanel = nil
        first.locking = true
        first.openIllustrations()
        #expect(first.libraryPanel == nil)
        first.locking = false
        first.rename()
        #expect(first.draft != nil)
        first.openIllustrations()
        #expect(first.libraryPanel == nil)
        first.cancel()
        first.openIllustrations()
        #expect(first.libraryPanel == .illustrations)
        first.libraryPanel = nil
        #expect(first.primary == "b" && first.document.file == original)
        #expect(second.canOpenIllustrations)
    }

    @Test func findPictures() async throws {
        let model = IllustrationShelf()
        try await model.load()
        #expect(model.results.count == 60 && model.current != nil)
        let catalog = try ExampleCatalog.bundled()
        for field in ExampleField.allCases {
            model.field = field
            #expect(model.results.count == 5 && model.current?.field == field)
            for topic in catalog.topics where topic.field == field {
                model.query = topic.alt
                #expect(model.results.contains { $0.id == topic.id })
                model.select(topic.id)
                #expect(model.current?.id == topic.id)
            }
            model.query = ""
        }
        model.query = "xyzq-none"
        #expect(model.current == nil && model.results.isEmpty)
        model.clear()
        #expect(model.results.count == 60)
        let first = try #require(model.current)
        model.move(by: 1)
        #expect(model.current?.id != first.id)
        model.move(by: -1)
        #expect(model.current?.id == first.id)
        model.move(by: -1)
        #expect(model.current?.id == first.id)
        let image = try await ShelfArtwork.thumbnail(first)
        #expect(max(image.width, image.height) <= 360)
        #expect(IllustrationPlacement.options(for: nil) == [.document])
    }

    @Test func sharableTextAfterRemovingArt() throws {
        let sample = try #require(ExampleCatalog.bundled().topics.first)
        let original = try sample.makeMap()
        let old = try #require(original.map.pictures.first)
        let file = try original.edited { try $0.map.deletePicture(old.id) }
        #expect(file.map.artworkCredits.isEmpty)
        #expect(IllustrationShelf.credits(in: file) == sample.credit)
        #expect(try IMXWriter.write(file).notices.contains(.credits))
        let reopened = try NativePackage.decode(MapDocument.package(file))
        #expect(IllustrationShelf.credits(in: reopened) == sample.credit)
        let editor = EditorSession(document: MapDocument(reopened))
        let sheet = MapExportSheet(editor: editor)
        #expect(sheet.credits == sample.credit)
        #expect(editor.document.file == reopened)
        let blank = EditorSession(document: MapDocument(MapFile()))
        #expect(MapExportSheet(editor: blank).credits.isEmpty)
    }

    @Test func intactCreditsAndDestinations() async throws {
        let catalog = try ExampleCatalog.bundled()
        let transit = try #require(catalog.topics.first { $0.id == "moving" })
        let space = try #require(catalog.topics.first { $0.id == "transit" })
        let art = try await ShelfArtwork.load(transit)
        let second = try await ShelfArtwork.load(space)
        let starter = try art.newMap()
        #expect(starter.map.ideas.count == 1 && starter.map.title == transit.title)
        #expect(starter.map.pictures.first?.alternateText == transit.alt)
        #expect(starter.map.artworkCredits.values.first == transit.illustrationCredit)
        let scene = try MapScene(starter)
        let pictureBox = try #require(scene.pictureBounds.values.first)
        let rootBox = try #require(scene.regions.values.first)
        #expect(!pictureBox.intersects(rootBox))
        let original = MapFile(map: MindMap(title: "Our work", id: "r"))
        let editor = EditorSession(document: MapDocument(original))
        let history = UndoManager()
        history.groupsByEvent = false
        editor.undo = history
        let snapshot = LibrarySelection(editor)
        #expect(IllustrationPlacement.options(for: editor).first == .attach)
        history.beginUndoGrouping()
        try snapshot.insert(art, as: .attach, editor: editor)
        history.endUndoGrouping()
        let first = try #require(editor.selectedPicture)
        #expect(first.alternateText == transit.alt && first.owner == "r")
        #expect(editor.document.file.map.idea("r")?.content.note == nil)
        #expect(throws: LocalIssue.stale) { try snapshot.insert(art, as: .floating, editor: editor) }
        history.undo()
        editor.synchronize()
        #expect(editor.document.file == original)
        history.redo()
        editor.synchronize()
        editor.undo = nil
        editor.selectPicture(first.id)
        #expect(IllustrationPlacement.options(for: editor).contains(.replace))
        try LibrarySelection(editor).insert(second, as: .replace, editor: editor)
        #expect(editor.selectedPicture?.id == first.id && editor.selectedPicture?.alternateText == space.alt)
        #expect(editor.document.file.map.artworkCredits.values.first?.notice == space.credit)
        let dir = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = LibrarySession(store: MapLibrary(at: dir))
        let photo = try await LibrarySelection(editor).capture(.image, editor: editor)
        let saved = try await store.add(photo, label: LibraryLabel("Sky"))
        let copy = try await store.store.open(saved.id)
        #expect(copy.artworkCredit?.notice == space.credit)
        editor.select("r")
        try LibrarySelection(editor).insert(copy, as: .attach, editor: editor)
        #expect(editor.selectedPicture?.alternateText == space.alt)
        editor.select("r")
        try LibrarySelection(editor).insert(art, as: .fill, editor: editor)
        #expect(editor.current?.imageKey != nil)
        try LibrarySelection(editor).insert(art, as: .background, editor: editor)
        #expect(editor.document.file.map.backdrop?.key == editor.current?.imageKey)
        try LibrarySelection(editor).insert(art, as: .floating, editor: editor)
        #expect(editor.selectedPicture != nil && editor.selectedPicture?.owner == nil)
        try LibrarySelection(editor).insert(art, as: .topic, editor: editor)
        let added = try #require(editor.current)
        #expect(added.kind == .central && added.title == transit.title)
        #expect(editor.document.file.map.pictures.last?.owner == added.id)
        #expect(editor.document.file.resources.count == 2)
        let final = editor.document.file
        #expect(try NativePackage.decode(MapDocument.package(final)) == final)
        let credits = IllustrationShelf.credits(in: final)
        #expect(credits.components(separatedBy: space.credit).count == 2)
        #expect(credits.components(separatedBy: transit.credit).count == 2)
        #expect(editor.issue == nil)
    }
}
