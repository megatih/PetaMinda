import Foundation
import MindaCore
import Testing

struct TableTests {
    @Test func coordinatesAndStructure() throws {
        for (input, row, column) in [("A1", 0, 0), ("z2", 1, 25), ("AA12", 11, 26), ("BL120", 119, 63)] {
            let address = try #require(CellAddress(input))
            #expect(address == CellAddress(row, column))
            #expect(address.name == input.uppercased())
        }
        for invalid in [
            "", "1", "a", "a0", "a00", "a-1", "1b", "b_8", "B22v", "a1234567890123456789", "AAAAAAAA1", "é1",
        ] {
            #expect(CellAddress(invalid) == nil)
        }
        var sheet = GridSheet(rows: 4, columns: 3)
        sheet[0, 0] = "Fruit"
        sheet[1, 0] = "Pear"
        sheet[1, 1] = "2"
        sheet[1, 2] = "=B2*10"
        var style = CellAppearance()
        style.bold = true
        style.text = "#123456"
        sheet.styles["B2"] = style
        try sheet.edit(.insertRow, at: CellAddress(1, 0))
        #expect(sheet.rows == 5 && sheet[2, 2] == "=B3*10")
        #expect(sheet.styles["B3"] == style)
        try sheet.edit(.insertColumn, at: CellAddress(0, 0))
        #expect(sheet.columns == 4 && sheet[2, 3] == "=C3*10" && sheet.styles["C3"] == style)
        try sheet.edit(.deleteRow, at: CellAddress(1, 0))
        try sheet.edit(.deleteColumn, at: CellAddress(0, 2))
        #expect(sheet[1, 2] == "=#REF!*10" && sheet.styles.isEmpty)
        #expect(sheet.values()[1][2] == "#REF!")
        #expect(throws: MapError.invalidFile) { try sheet.edit(.deleteColumn, at: CellAddress(1, 25)) }
        var single = GridSheet(rows: 1, columns: 1)
        #expect(throws: MapError.invalidFile) { try single.edit(.deleteColumn, at: .init(0, 0)) }
        #expect(throws: MapError.invalidFile) { try single.edit(.deleteRow, at: .init(0, 0)) }
        var book = TableBook()
        book.sheets.append(sheet)
        #expect(try TableBook.read(book.encoded()) == book)
        book.active = 3
        #expect(throws: MapError.invalidFile) { try book.encoded() }
        #expect(throws: MapError.invalidFile) { try TableBook.read(Data()) }
    }

    @Test func formulasFormattingAndErrors() throws {
        var sheet = GridSheet(rows: 12, columns: 3)
        let cases = [
            ["12", "3.5", "=A1+B1*2"],
            ["10", "=A2/2", "=(A2+B2)*2"],
            ["label", "-4", "=SUM(A1:B3)"],
            ["=AVERAGE(A1:A3)", "=min(B1:B3)", "=MAX(B1:B3)"],
            ["=C5", "=A5", "=B5"],
            ["=1/0", "=C99", "=XYZ(1)"],
            ["=-2^2", "=2^3^2", "=10%*100"],
            ["=ROUND(3.14159,2)", "=count(A1:B3)", "=sum(1,2,3)"],
            ["= 5 + (6/3)", "=(1+", "=1+label"],
            ["=SUM(B3:A1)", "=A3+1", "=1e-3*2"],
            ["'=SUM(B3:A1)", "=A1", "=.5"],
            ["=C12", "=C12", "=SUM(A1:A2)"],
        ]
        for (i, row) in cases.enumerated() { for (j, text) in row.enumerated() { sheet[i, j] = text } }
        let values = sheet.values()
        #expect(values[0] == ["12", "3.5", "19"])
        #expect(values[1] == ["10", "5", "30"])
        #expect(values[2][2] == "26.5")
        #expect(values[3] == ["11", "-4", "5"])
        #expect(values[4] == ["#CYCLE!", "#CYCLE!", "#CYCLE!"])
        #expect(values[5] == ["#DIV/0!", "#REF!", "#NAME?"])
        #expect(values[6] == ["-4", "512", "10"])
        #expect(values[7] == ["3.14", "5", "6"])
        #expect(values[8] == ["7", "#VALUE!", "#NAME?"])
        #expect(values[9] == ["26.5", "#VALUE!", "0.002"])
        #expect(values[10] == ["=SUM(B3:A1)", "12", "0.5"])
        #expect(values[11] == ["22", "22", "22"])
        var style = CellAppearance()
        style.format = .percent
        sheet.styles["C11"] = style
        style.format = .decimal
        sheet.styles["A1"] = style
        #expect(sheet.values()[10][2] == "50%")
        #expect(sheet.values()[0][0] == "12.00")
    }

    @Test func decimalRounding() {
        let cases = [
            ("ROUNDUP(1.1,2)", "1.1"), ("ROUNDDOWN(0.29,2)", "0.29"),
            ("ROUND(-1.005,2)", "-1.01"), ("ROUNDUP(0.1+0.2,1)", "0.3"),
            ("ROUNDUP(-12.2,-1)", "-20"), ("ROUNDDOWN(-12.2,-1)", "-10"),
            ("ROUNDUP(1e-200,2)", "0.01"), ("ROUND(1e200,2)", "1e+200"),
            ("ROUND(-0.001,2)", "0"), ("ROUNDUP(-1.0000001,2)", "-1.01"),
        ]
        var sheet = GridSheet(rows: cases.count, columns: 1)
        for (row, entry) in cases.enumerated() { sheet[row, 0] = "=" + entry.0 }
        for (entry, output) in zip(cases, sheet.values()) {
            #expect(output[0] == entry.1, "\(entry.0) gave \(output[0])")
        }
    }

    @Test func worksheetExtensions() throws {
        var grid = GridSheet(rows: 4, columns: 4)
        let rows = [
            ["61", "2", "=ROUNDUP($A$1/B$1,0)", "=ROUNDDOWN(-3.59,1)"],
            ["=INT(-2.1)", "=SQRT(81)", "=MEDIAN(A1:B2)", "=PRODUCT(A1:B1,2)"],
            ["=SQRT(-1)", "=ROUNDUP(10,16)", "=MEDIAN(A1:B1,4)", "=1e999"],
            ["=PRODUCT(4,A1:B1)", "=$A1", "=SUM($A$1:$B1)", "=SQRT(1,2)"],
        ]
        for (r, row) in rows.enumerated() {
            for (c, value) in row.enumerated() { grid[r, c] = value }
        }
        #expect(grid.values() == [
            ["61", "2", "31", "-3.5"], ["-3", "9", "5.5", "244"],
            ["#NUM!", "#VALUE!", "4", "#NUM!"], ["488", "61", "63", "#VALUE!"],
        ])
        try grid.edit(.insertRow, at: CellAddress(0, 0))
        try grid.edit(.insertColumn, at: CellAddress(0, 0))
        #expect(grid[1, 3] == "=ROUNDUP($B$2/C$2,0)")
        #expect(grid[4, 3] == "=SUM($B$2:$C2)")
        #expect(grid.values()[1][3] == "31")
        try grid.edit(.deleteColumn, at: CellAddress(0, 1))
        #expect(grid.values()[1][2] == "#REF!")
    }

    @Test func untrustedExpressionsAreBounded() {
        var sheet = GridSheet(rows: 5, columns: 2)
        sheet[0, 0] = "=" + String(repeating: "(", count: 8000)
        sheet[1, 0] = "=" + String(repeating: "-", count: 8000) + "1"
        sheet[2, 0] = "=" + String(repeating: "1^", count: 8000) + "1"
        sheet[3, 0] = "=WEBSERVICE(\"https://example.org\")"
        sheet[4, 0] = "=1/0"
        sheet[4, 1] = "=a5+2"
        let values = sheet.values()
        #expect(values.allSatisfy { $0[0].hasPrefix("#") })
        #expect(values[4][1] == "#DIV/0!")
    }

    @Test func delimitedTextAndPaste() throws {
        let csv = "町,\"value, now\",note\r\nOne,2,\"Two\nlines\"\r\nQ,\"\"\"quote\"\"\",x\r\n"
        var sheet = try GridSheet(delimited: csv, separator: ",")
        #expect(sheet.rows == 3 && sheet.columns == 3)
        #expect(sheet[1, 2] == "Two\nlines" && sheet[2, 1] == "\"quote\"")
        #expect(try GridSheet(delimited: sheet.export(separator: ","), separator: ",").cells == sheet.cells)
        try sheet.paste("3\t5\n8\t13", at: CellAddress(2, 2))
        #expect(sheet.rows == 4 && sheet.columns == 4 && sheet[3, 3] == "13")
        #expect(throws: MapError.invalidFile) { try GridSheet(delimited: "a,\"test", separator: ",") }
        #expect(throws: MapError.limitExceeded) { try sheet.paste("a\tb", at: CellAddress(0, 63)) }
        #expect(throws: MapError.limitExceeded) {
            try GridSheet(delimited: String(repeating: "x\n", count: 4096), separator: ",")
        }
        #expect(sheet.columns == 4)
    }
}
