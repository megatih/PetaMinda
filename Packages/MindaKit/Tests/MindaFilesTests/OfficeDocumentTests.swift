import AppKit
import MindaCore
import Testing
@testable import MindaFiles

struct OfficeDocumentTests {
    func example() throws -> MapFile {
        var map = MindMap(title: "Bridge & 港", id: "root")
        map.ideas[0].content.note = MapNote("Main notes\nSecond line")
        var first = Idea(id: "build", parent: "root", title: "One < Two", position: CGPoint(x: 310, y: -94))
        first.content.note = MapNote("Case & example")
        first.content.links = [MapLink(name: "Local", kind: .file, localID: UUID())]
        var work = Idea(id: "dig", parent: "build", title: "=Check", position: CGPoint(x: 490, y: -104))
        var plan = PlanItem(start: ScheduleTime(seconds: 0), finish: ScheduleTime(seconds: 3600))
        plan.progress = 50
        plan.resources = [ProjectResource("Rental", cost: "125.35"), ProjectResource("Materials", cost: "4.65")]
        plan.assignee = "Sam"
        work.task = plan
        var second = Idea(id: "walk", parent: "root", title: "Walk", position: CGPoint(x: -280, y: 10))
        second.content.note = MapNote("Safety review")
        map.ideas += [first, work, second]
        var file = MapFile(map: map)
        let pixel = ArchiveOutlineTests().image
        try file.insertPicture(pixel, size: CGSize(width: 1, height: 1), placement: .attached("build"))
        return file
    }

    @Test func publishedOverviewHidesBadges() throws {
        let file = try example()
        let art = try OfficeReport(file, options: OfficeOptions(), includePictures: true)
        var hidden = file
        hidden.map.hiddenDetails = Set(DetailKind.allCases)
        let baseline = try OfficeReport(hidden, options: OfficeOptions(), includePictures: true)
        #expect(art.topics[0].pictures[0].data == baseline.topics[0].pictures[0].data)
        #expect(art.topics[0].notes == baseline.topics[0].notes)
    }

    @Test func excludeDetachedIdeasFromOverview() throws {
        let file = try example()
        var multi = file
        multi.map.ideas.append(
            Idea(id: "extra", parent: nil, title: "Private", position: CGPoint(x: 2000, y: 900)))
        var options = OfficeOptions()
        options.floating = false
        let before = try OfficeReport(file, options: options, includePictures: true)
        let after = try OfficeReport(multi, options: options, includePictures: true)
        #expect(before.topics.count == after.topics.count)
        #expect(before.topics.first?.pictures.first?.data == after.topics.first?.pictures.first?.data)
        options.floating = true
        let all = try OfficeReport(multi, options: options, includePictures: true)
        #expect(all.topics.count == after.topics.count + 1)
        #expect(all.topics.first?.pictures.first?.data != after.topics.first?.pictures.first?.data)
    }

    @Test func alternativeText() throws {
        var file = try example()
        file.map.pictures[0].alternateText = "A rope & wood walkway"
        let data = try OfficeWriter.document(file, format: .docx, options: OfficeOptions())
        let entries = try MapArchive.unpack(data.data)
        let content = String(decoding: try #require(entries["word/document.xml"]), as: UTF8.self)
        #expect(content.contains("descr=\"A rope &amp; wood walkway\""))
        let html = String(decoding: try WebPage.write(file, options: WebOptions()).data, as: UTF8.self)
        #expect(html.contains("alt=\"A rope &amp; wood walkway\""))
    }

    @Test func modernWord() throws {
        let source = try example()
        var options = OfficeOptions()
        options.contents = true
        options.numbered = true
        options.indented = true
        let data = try OfficeWriter.document(source, format: .docx, options: options)
        #expect(data.notices.contains(.localLinks))
        let entries = try MapArchive.unpack(data.data)
        #expect(entries["word/styles.xml"] != nil && entries["word/footer1.xml"] != nil)
        #expect(entries["word/numbering.xml"] != nil)
        #expect(entries.keys.filter { $0.hasPrefix("word/media/") }.count == 2)
        let content = String(decoding: try #require(entries["word/document.xml"]), as: UTF8.self)
        #expect(content.contains("TOC") && content.contains("One &lt; Two") && !content.contains("file:"))
        let read = try OutlineReader.read(data.data, pathExtension: "docx").file
        #expect(read.map.ideas.map(\.title) == source.map.ideas.map(\.title))
        #expect(read.map.ideas.map { $0.content.note?.text } == source.map.ideas.map { $0.content.note?.text })
        #expect(read.map.ideas[2].parent == read.map.ideas[1].id)
        #expect(read.map.pictures.count == 1)
        options.includeNotes = false
        options.numbered = false
        options.pageNumbers = false
        options.overview = false
        options.pictures = false
        let stripped = try OfficeWriter.document(source, format: .docx, options: options)
        let parts = try MapArchive.unpack(stripped.data)
        #expect(parts["word/numbering.xml"] == nil && parts["word/footer1.xml"] == nil)
        #expect(!parts.keys.contains { $0.hasPrefix("word/media/") })
        #expect(
            try OutlineReader.read(stripped.data, pathExtension: "docx").file.map.ideas.allSatisfy {
                $0.content.note == nil
            })
    }

    @Test func openTextAndBinaryWord() throws {
        let file = try example()
        var options = OfficeOptions()
        options.contents = true
        options.numbered = true
        let odt = try OfficeWriter.document(file, format: .odt, options: options).data
        let parts = try MapArchive.unpack(odt)
        #expect(parts["mimetype"] == Data("application/vnd.oasis.opendocument.text".utf8))
        #expect(odt[8] == 0 && odt[9] == 0 && odt[30..<38] == Data("mimetype".utf8))
        #expect(parts["META-INF/manifest.xml"] != nil && parts["styles.xml"] != nil)
        #expect(parts.keys.filter { $0.hasPrefix("Pictures/") }.count == 2)
        let body = try XMLTree.read(#require(parts["content.xml"]))
        #expect(body.plainText().contains("One < Two") && body.plainText().contains("Second line"))
        let word = try OfficeWriter.document(file, format: .doc)
        let parsed = try OutlineReader.read(word.data, pathExtension: "doc")
        let words = parsed.file.map.ideas.flatMap { [$0.title, $0.content.note?.text ?? ""] }.joined(
            separator: " ")
        #expect(words.contains("Bridge & 港") && words.contains("Walk") && words.contains("Case & example"))
        #expect(word.notices.contains(.labels))
        #expect(throws: MapError.invalidFile) {
            try OfficeWriter.document(MapFile(map: MindMap(title: "\u{1}")), format: .docx)
        }
    }
}
