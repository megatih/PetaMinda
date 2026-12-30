import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct SpreadsheetTests {
    @Test func tableWithCosts() throws {
        var file = try OfficeDocumentTests().example()
        try file.map.modify("dig") {
            $0.task?.resources.append(ProjectResource("Break", cost: "€3.40"))
            $0.content.note = MapNote("Quote & review\n第二")
        }
        var options = OfficeOptions()
        options.project = true
        options.finance = true
        options.nested = true
        options.spaced = true
        let cells = try OfficeSheet(file, options: options)
        #expect(cells.rows.count == 7 && cells.rows[3].level == 2)
        #expect(cells.rows.last?.values.last == .number("130"))
        #expect(cells.notices.contains(.calculations))
        for type: OfficeFormat in [.xlsx, .ods] {
            let result = try OfficeWriter.document(file, format: type, options: options)
            let parts = try MapArchive.unpack(result.data)
            let data = try #require(parts[type == .xlsx ? "xl/worksheets/sheet1.xml" : "content.xml"])
            let root = try XMLTree.read(data)
            let text = String(decoding: data, as: UTF8.self)
            #expect(text.contains("=Check") && text.contains("€3.40") && text.contains("第二"))
            #expect(!text.contains("<f>") && !text.contains("table:formula"))
            if type == .xlsx {
                #expect(parts["xl/workbook.xml"] != nil && parts["xl/styles.xml"] != nil)
                #expect(text.contains("outlineLevel=\"2\"") && text.contains("<v>130</v>"))
                #expect(root.part("sheetData")?.parts("row").count == 7)
            } else {
                #expect(parts["mimetype"] == Data("application/vnd.oasis.opendocument.spreadsheet".utf8))
                #expect(text.contains("table-row-group") && text.contains("office:value=\"130\""))
            }
        }
    }

    @Test func flatAndLimited() throws {
        var file = try OfficeDocumentTests().example()
        var options = OfficeOptions()
        options.nested = false
        options.project = false
        options.finance = false
        options.includeNotes = false
        let cells = try OfficeSheet(file, options: options)
        #expect(cells.rows.count == 5 && cells.rows.allSatisfy { $0.level == 0 })
        #expect(cells.rows[0].values.contains(.text("Parent")))
        for type: OfficeFormat in [.xlsx, .ods] {
            let data = try OfficeWriter.document(file, format: type, options: options)
            let parts = try MapArchive.unpack(data.data)
            let text = String(
                decoding: try #require(parts[type == .xlsx ? "xl/worksheets/sheet1.xml" : "content.xml"]),
                as: UTF8.self)
            #expect(!text.contains("Sam") && !text.contains("125.35") && !text.contains("Second line"))
        }
        try file.map.modify("dig") { $0.title = String(repeating: "a", count: 32768) }
        #expect(throws: MapError.limitExceeded) { try OfficeWriter.document(file, format: .xlsx) }
    }
}
