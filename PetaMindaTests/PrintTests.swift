import AppKit
import Foundation
import MindaCore
import MindaGeometry
import PDFKit
import Testing
@testable import PetaMinda

@MainActor struct PrintTests {
    @Test func printPreview() async throws {
        let dir = URL.temporaryDirectory
        let original = dir.appending(path: UUID().uuidString + ".pdf")
        let target = dir.appending(path: UUID().uuidString + ".pdf")
        defer { try? FileManager.default.removeItem(at: target) }
        var map = MindMap(title: "Ocean route", id: "o")
        _ = try map.add(to: "o", title: "Bay")
        let document = MapDocument(MapFile(map: map), importedFrom: original)
        let editor = EditorSession(document: document)
        var request = PrintRequest(editor)
        request.paper.scale = .grid
        request.paper.header = "Bays"
        let job = try await PrintJob.prepare(request, file: document.file, revision: document.revision)
        #expect(job.count == 4)
        let pdf = try #require(PDFDocument(data: job.pdf))
        #expect(pdf.pageCount == 4)
        #expect(pdf.page(at: 0)?.string?.contains("Bays") == true)
        await #expect(throws: LocalIssue.overwrite) {
            try await job.save(to: original, pages: "1", editor: editor)
        }
        try await job.save(to: target, pages: "2, 4", editor: editor)
        let selected = try #require(PDFDocument(url: target))
        #expect(selected.pageCount == 2)
        #expect(selected.page(at: 0)?.string?.contains("2 / 4") == true)
        await #expect(throws: PaperError.page) { try await job.subset("7") }
        editor.printChoices = request
        #expect(PrintRequest(editor) == request)
        let second = EditorSession(document: document)
        #expect(PrintRequest(second).paper.header.isEmpty)
        editor.fold()
        await #expect(throws: LocalIssue.stale) {
            try await job.save(to: target, pages: "", editor: editor)
        }
        #expect(PDFDocument(url: target)?.pageCount == 2)
    }

    @Test func handout() async throws {
        var map = MindMap(title: "Field study", id: "a")
        let deck = SlideDeck(name: "Workshop", slides: [MapSlide(nil), MapSlide("a"), MapSlide("a")])
        _ = try map.storeDeck(deck)
        let editor = EditorSession(document: MapDocument(MapFile(map: map)))
        var request = PrintRequest(editor)
        request.drawing.workspace = .presentation
        request.perPage = 2
        #expect(request.drawing.deck == deck.id)
        let job = try await PrintJob.prepare(request, file: editor.document.file, revision: 0)
        #expect(job.count == 2)
        request.drawing.deck = nil
        let bad = request
        await #expect(throws: PresentationError.unknownDeck) {
            try await PrintJob.prepare(bad, file: editor.document.file, revision: 0)
        }
    }
}
