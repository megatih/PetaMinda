import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct PowerPointBinaryTests {
    private func contains(_ body: Data, _ name: String) -> Bool {
        guard let value = name.data(using: .utf16LittleEndian) else { return false }
        return body.range(of: value) != nil
    }
    @Test func storedSlides() throws {
        let file = try OfficeDocumentTests().example()
        var options = OfficeOptions()
        options.questions = true
        for transition in OfficeTransition.allCases {
            options.transition = transition
            let stage = try OfficeSlides(file, options: options)
            let result = try OfficeWriter.document(file, format: .ppt, options: options)
            let body = try CompoundFile(result.data)
            let data = try body.read(["PowerPoint Document"])
            let media = try body.read(["Pictures"])
            let user = try BinaryBlock(body.read(["Current User"]))
            #expect(try user.word(2) == 4086)
            #expect(try user.int(12) == 0xe391_c05f)
            let edit = try user.int(16)
            let records = BinaryBlock(data)
            #expect(try records.word(edit + 2) == 4085)
            let directory = try records.int(edit + 20)
            #expect(try records.word(directory + 2) == 6002)
            let count = try records.int(directory + 8) >> 20
            #expect(count == stage.pages.count * 2 + 3)
            var pageTypes = [Int]()
            for i in 0..<count {
                let p = try records.int(directory + 12 + i * 4)
                pageTypes.append(try records.word(p + 2))
                #expect(try p + 8 + records.int(p + 4) <= directory)
            }
            #expect(pageTypes.prefix(3) == [1000, 1016, 1008])
            #expect(pageTypes.filter { $0 == 1006 }.count == stage.pages.count)
            #expect(
                contains(data, "Case & example") && contains(data, "Questions?") && contains(data, "One < Two"))
            #expect(media[25..<33] == Data([137, 80, 78, 71, 13, 10, 26, 10]))
        }
    }

    @Test func deckAndOmissions() throws {
        let file = try OfficeDocumentTests().example()
        var slide = MapSlide("walk")
        slide.style.notes = "Presenter instructions"
        let deck = SlideDeck(name: "Key points", slides: [slide, MapSlide(nil)])
        var options = OfficeOptions()
        options.includeNotes = false
        let result = try OfficeWriter.presentation(
            file, deck: deck, format: .ppt, selection: [0], options: options)
        let body = try CompoundFile(result.data)
        let data = try body.read(["PowerPoint Document"])
        #expect(!contains(data, "Presenter instructions"))
        let pictures = try BinaryBlock(body.read(["Pictures"]))
        #expect(try pictures.int(4) + 8 == pictures.count)
        options.overview = false
        options.pictures = false
        let plain = try OfficeWriter.document(file, format: .ppt, options: options)
        let small = try CompoundFile(plain.data)
        #expect(throws: MapError.unsupportedVersion) { try small.read(["Pictures"]) }
        #expect(try !contains(small.read(["PowerPoint Document"]), "Safety review"))
    }
}
