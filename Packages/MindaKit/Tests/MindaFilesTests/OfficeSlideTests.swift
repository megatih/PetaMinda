import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct OfficeSlideTests {
    @Test func outline() throws {
        var file = try OfficeDocumentTests().example()
        for i in 0..<14 { _ = try file.map.add(to: "build", title: "Check \(i)") }
        var options = OfficeOptions()
        options.questions = true
        options.transition = .wipe
        let stage = try OfficeSlides(file, options: options)
        #expect(stage.pages.count >= 6)
        #expect(stage.pages.first?.title == "Bridge & 港")
        #expect(stage.pages.last?.title == "Questions?")
        #expect(stage.pages.map(\.notes).joined().contains("Case & example"))
        let package = try OfficeWriter.document(file, format: .pptx, options: options)
        let entries = try MapArchive.unpack(package.data)
        let manifest = try XMLTree.read(#require(entries["ppt/presentation.xml"]))
        #expect(manifest.part("sldIdLst")?.children.count == stage.pages.count)
        #expect(entries["ppt/slideMasters/slideMaster1.xml"] != nil)
        #expect(entries["ppt/theme/theme1.xml"] != nil)
        let xml = entries.filter { $0.key.hasPrefix("ppt/slides/slide") }.values.map {
            String(decoding: $0, as: UTF8.self)
        }.joined()
        #expect(xml.contains("One &lt; Two") && xml.contains("Check 13") && xml.contains("=Check"))
        #expect(xml.contains("<p:wipe") && !xml.contains("Safety review"))
        let notes = entries.filter { $0.key.hasPrefix("ppt/notesSlides/notesSlide") }.values.map {
            String(decoding: $0, as: UTF8.self)
        }.joined()
        #expect(notes.contains("Safety review"))
        let odp = try OfficeWriter.document(file, format: .odp, options: options)
        let raw = try MapArchive.unpack(odp.data)
        #expect(raw["mimetype"] == Data("application/vnd.oasis.opendocument.presentation".utf8))
        let root = try XMLTree.read(#require(raw["content.xml"]))
        let slides = try #require(root.part("body", "presentation")?.parts("page"))
        #expect(slides.count == stage.pages.count && slides.first?.plainText().contains("Bridge & 港") == true)
        #expect(slides.last?.plainText().contains("Questions?") == true)
        #expect(slides.compactMap { $0.part("notes") }.contains { $0.plainText().contains("Safety review") })
    }
    @Test func framedDeck() throws {
        var file = try OfficeDocumentTests().example()
        var start = MapSlide("walk")
        start.style.notes = "After introductions"
        let deck = SlideDeck(name: "Talk", slides: [start, MapSlide(nil), MapSlide("build")])
        _ = try file.map.storeDeck(deck)
        var options = OfficeOptions()
        options.deck = deck.id
        options.transition = .fade
        let deckPages = try OfficeSlides(file, options: options)
        #expect(deckPages.pages.map(\.title) == ["Walk", "Overview", "One < Two"])
        #expect(
            deckPages.pages[0].notes.contains("After introductions")
                && deckPages.pages[0].notes.contains("Safety review"))
        for format: OfficeFormat in [.pptx, .odp] {
            let result = try OfficeWriter.presentation(
                file, deck: deck, format: format, selection: [0, 2], options: options)
            let members = try MapArchive.unpack(result.data)
            #expect(result.notices.contains(.media))
            #expect(members.keys.filter { $0.hasSuffix(".png") }.count == 2)
            #expect(
                members.values.contains {
                    String(data: $0, encoding: .utf8)?.contains("After introductions") == true
                })
            var silent = options
            silent.includeNotes = false
            let copy = try OfficeWriter.document(file, format: format, options: silent)
            let pages = try MapArchive.unpack(copy.data)
            #expect(
                !pages.values.contains {
                    String(data: $0, encoding: .utf8)?.contains("After introductions") == true
                })
        }
        #expect(throws: PresentationError.invalidSelection) {
            try OfficeWriter.presentation(file, deck: deck, format: .odp, selection: [4], options: options)
        }
        #expect(throws: MapError.invalidFile) {
            try OfficeWriter.presentation(file, deck: deck, format: .docx, selection: [0], options: options)
        }
    }
}
