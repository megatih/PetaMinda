import CoreGraphics
import Foundation
import MindaCore
import MindaFiles
import MindaRender
import Testing
import UniformTypeIdentifiers
@testable import PetaMinda

@MainActor struct ExportTests {
    @Test func exportAndClose() async throws {
        let source = FileManager.default.temporaryDirectory.appending(path: "First.IMX")
        let next = source.deletingLastPathComponent().appending(path: UUID().uuidString + ".imx")
        defer { try? FileManager.default.removeItem(at: next) }
        var file = MapFile(map: MindMap(title: "Topic / <a:b>"))
        let child = try file.map.add(to: file.map.ideas[0].id, title: "Context")
        file.map.ideas[0].spatial.object = .book
        file.map.ideas[0].collapsed = true
        let document = MapDocument(file, importedFrom: source)
        let editor = EditorSession(document: document)
        let job = MapOutput(file: file, revision: document.revision)
        #expect(!job.title.contains("/") && !job.title.contains(":"))
        #expect(!job.valid(source, editor: editor))
        #expect(!job.valid(source.deletingPathExtension().appendingPathExtension("imx"), editor: editor))
        #expect(job.valid(next, editor: editor))
        #expect(!job.valid(next.deletingPathExtension().appendingPathExtension("jpg"), editor: editor))
        let package = next.deletingLastPathComponent().appending(path: "Other.petaminda")
        #expect(!job.valid(package.appending(path: "name.imx"), editor: editor))
        let sameSuffix = next.deletingLastPathComponent().appending(path: "io.github.megatih.PetaMinda")
        #expect(!job.valid(sameSuffix.appending(path: "name.imx"), editor: editor))
        let copy = try await OutputWorker.prepare(job, file: file)
        #expect(copy.file.notices.contains(.layouts))
        #expect(copy.image != nil)
        let old = Data([6, 2])
        try old.write(to: next)
        try await job.save(copy, to: next, editor: editor)
        #expect(try Data(contentsOf: next) == copy.file.data)
        let imported = try IMXReader.read(copy.file.data)
        #expect(imported.map.idea(child)?.title == "Context")
        #expect(imported.map.ideas[0].collapsed)
        #expect(document.revision == 0 && document.file == file)
        let imx = try MapArchive.unpack(copy.file.data)
        #expect(try imx["thumbnail.png"] == MapPreview(imported).png())
        editor.fold()
        try old.write(to: next)
        await #expect(throws: LocalIssue.stale) { try await job.save(copy, to: next, editor: editor) }
        #expect(try Data(contentsOf: next) == old)
    }

    @Test func localOutlineAndPreview() async throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString + ".opml")
        defer { try? FileManager.default.removeItem(at: url) }
        let data = Data(
            #"<opml><body><outline text="Study"><outline text="Action" note="details"/></outline></body></opml>"#
                .utf8)
        try data.write(to: url)
        let result = try await PreparedImport.load(url)
        let file = result.transfer.file
        #expect(file.map.ideas.last?.content.note?.text == "details" && result.image.width > 0)
        let document = MapDocument(file, importedFrom: url)
        let editor = EditorSession(document: document)
        var request = MapOutput(file: file, revision: 0)
        request.kind = .opml
        #expect(!request.valid(url, editor: editor))
        let withNote = try await OutputWorker.prepare(request, file: file)
        #expect(withNote.file.notices.contains(.outline) && withNote.image != nil)
        request.includeNotes = false
        let without = try await OutputWorker.prepare(request, file: file)
        #expect(!String(decoding: without.file.data, as: UTF8.self).contains("details"))
        #expect(without.request != withNote.request)
        request.kind = .txt
        let plain = try await OutputWorker.prepare(request, file: file)
        #expect(String(decoding: plain.file.data, as: UTF8.self) == "Study\n\tAction\n")
        #expect(try Data(contentsOf: url) == data)
        let missing = url.deletingLastPathComponent().appending(path: UUID().uuidString + ".mm")
        await #expect(throws: (any Error).self) { try await PreparedImport.load(missing) }
    }

    @Test func officeCopies() async throws {
        var file = try Starter.rail()
        let deck = SlideDeck(name: "Check", slides: [MapSlide(nil)])
        _ = try file.map.storeDeck(deck)
        var job = MapOutput(file: file, revision: 5)
        job.office.numbered = true
        for type in OfficeFormat.allCases {
            job.kind = try #require(CopyFormat(rawValue: type.rawValue))
            #expect(job.kind.type.tags[.filenameExtension]?.contains(type.rawValue) == true)
            job.office.deck = type == .pptx ? deck.id : nil
            let result = try await OutputWorker.prepare(job, file: file)
            #expect(result.request == job && result.image != nil && !result.file.data.isEmpty)
            if type == .docx {
                let copy = try OutlineReader.read(result.file.data, pathExtension: "docx")
                #expect(copy.file.map.title == file.map.title)
            }
        }
    }
    @Test func standalonePage() async throws {
        let file = try Starter.rail()
        var job = MapOutput(file: file, revision: 0)
        job.kind = .html
        job.web.depth = 1
        let web = try await OutputWorker.prepare(job, file: file)
        #expect(job.type == .html && job.filename.hasSuffix(".html"))
        let text = String(decoding: web.file.data, as: UTF8.self)
        #expect(text.contains("A weekend") && text.contains("Sunset ferry") && !text.contains("<script"))
        #expect(web.image != nil)
    }

    @Test func graphicCopies() async throws {
        let file = try Starter.rail()
        let editor = EditorSession(document: MapDocument(file))
        var job = MapOutput(file: file, revision: editor.document.revision)
        job.drawing.root = file.map.ideas[1].id
        job.drawing.size.pixels = 512
        for kind: CopyFormat in [.png, .jpg, .pdf, .svg, .svgz] {
            job.kind = kind
            let copy = try await OutputWorker.prepare(job, file: file)
            #expect(copy.request == job && copy.image != nil && copy.dimensions != nil)
            let size = try #require(copy.dimensions)
            #expect(max(size.height, size.width) == 512)
            #expect(job.filename.hasSuffix("." + kind.rawValue))
            #expect(job.valid(URL(filePath: "/tmp/Picture." + kind.rawValue), editor: editor))
        }
        job.drawing.embed = false
        #expect(job.type == .zip && job.filename.hasSuffix(".zip"))
        #expect(!job.valid(URL(filePath: "/tmp/Picture.svgz"), editor: editor))
        let linked = try await OutputWorker.prepare(job, file: file)
        #expect(try MapArchive.unpack(linked.file.data)["Map.svgz"] != nil)
        job.drawing.workspace = .project
        await #expect(throws: MapError.unsupportedVersion) { try await OutputWorker.prepare(job, file: file) }
        job.kind = .png
        #expect(job.type == .png)
        job.drawing.workspace = .presentation
        job.drawing.deck = nil
        await #expect(throws: PresentationError.unknownDeck) { try await OutputWorker.prepare(job, file: file) }
    }

    @Test func templateAndCancel() async throws {
        let file = MapFile(map: MindMap(title: "Learning"))
        var job = MapOutput(file: file, revision: 0)
        job.kind = .imtx
        job.category = "Library"
        job.subcategory = "Practice"
        let ready = try await OutputWorker.prepare(job, file: file)
        let items = try IMXReader.collection(ready.file.data)
        #expect(items.count == 1 && items[0].title == job.title && items[0].category == "Library")
        let saved = try IMXReader.read(items[0].data)
        #expect(saved.map.title == file.map.title)
        let action = Task { try await OutputWorker.prepare(job, file: file) }
        action.cancel()
        await #expect(throws: CancellationError.self) { try await action.value }
        job.category = "../Private"
        await #expect(throws: MapError.invalidFile) { try await OutputWorker.prepare(job, file: file) }
    }
}
