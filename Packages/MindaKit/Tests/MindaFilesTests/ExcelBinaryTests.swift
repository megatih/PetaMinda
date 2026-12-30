import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct ExcelBinaryTests {
    @Test func groupAndNumbers() throws {
        let input = try OfficeDocumentTests().example()
        var options = OfficeOptions()
        options.spaced = true
        options.finance = true
        let result = try OfficeWriter.document(input, format: .xls, options: options)
        let sheet = try #require(BinaryTable.read(result.data).sheets.first)
        #expect(sheet[1, 1] == "Bridge & 港" && sheet[3, 1] == "'=Check")
        #expect(sheet[3, 5] == "1" && sheet[3, 6] == "50")
        #expect(sheet[5, 1] == "Walk" && sheet[6, 1] == "Total" && sheet[6, sheet.columns - 1] == "130")
        #expect(sheet[1, 2] == "Main notes\nSecond line")
        let body = try BinaryBlock(CompoundFile(result.data).read(["Workbook"]))
        var p = 0
        var sheetOffset = 0
        var groups = [Int]()
        var blocks = [Int]()
        while p + 4 <= body.count {
            let type = try body.word(p)
            let count = try body.word(p + 2)
            #expect(count <= 8224)
            if type == 0x85 { sheetOffset = try body.int(p + 4) }
            if type == 0x208 { groups.append(try body.byte(p + 16) & 7) }
            if type == 0x20b {
                for pos in stride(from: 16, to: count, by: 4) { blocks.append(try body.int(p + 4 + pos)) }
            }
            if type == 0x06 { Issue.record("Unexpected formula") }
            p += 4 + count
        }
        #expect(try body.word(sheetOffset) == 0x809)
        #expect(groups == [0, 0, 1, 2, 0, 1, 0])
        #expect(blocks.count == 1)
        for pos in blocks {
            #expect(try body.word(pos) == 0xd7)
            #expect(try body.word(pos - body.int(pos + 4)) == 0x208)
        }
    }

    @Test func continuation() throws {
        var file = try OfficeDocumentTests().example()
        let long = String(repeating: "💧a", count: 4150)
        try file.map.modify("walk") { $0.content.note = MapNote(long) }
        for n in 0..<75 {
            _ = try file.map.add(to: "root", title: "番号 \(n)" + String(repeating: "\u{3042}", count: 150))
        }
        let data = try OfficeWriter.document(file, format: .xls).data
        let sheet = try #require(BinaryTable.read(data).sheets.first)
        #expect(sheet[4, 2] == long)
        #expect(sheet.rows == 80 && sheet[79, 1].hasPrefix("番号 74"))
    }

    @Test func corruptContinue() throws {
        let header = BinaryBlock(Data([1, 0, 0, 0, 1, 0, 0, 0, 3, 0, 0, 65]))
        let chunk = BinaryBlock(Data([1, 48, 48, 49, 48]))
        #expect(try StringTableReader.read([header, chunk]) == ["A\u{3030}\u{3031}"])
        #expect(throws: (any Error).self) { try StringTableReader.read([header, BinaryBlock(Data([1, 4]))]) }
        #expect(throws: (any Error).self) { try StringTableReader.read([header]) }
    }
}
