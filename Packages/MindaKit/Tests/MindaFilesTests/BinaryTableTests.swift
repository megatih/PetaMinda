import Foundation
import MindaCore
import Testing
@testable import MindaFiles

private func word(_ n: Int) -> [UInt8] { [UInt8(truncatingIfNeeded: n), UInt8(truncatingIfNeeded: n >> 8)] }
private func dword(_ n: Int) -> [UInt8] { word(n) + word(n >> 16) }
private func wide(_ text: String) -> [UInt8] { text.utf16.flatMap { word(Int($0)) } }
private func record(_ id: Int, _ bytes: [UInt8]) -> [UInt8] { word(id) + word(bytes.count) + bytes }

private func workbook() -> Data {
    let begin = record(0x809, word(0x600) + word(5) + Array(repeating: 0, count: 12))
    let end = record(10, [])
    var strings = dword(2) + dword(2)
    strings += word(2) + [1] + wide("野鳥")
    strings += word(5) + [0] + Array("Count".utf8)
    let sst = record(0xfc, strings)
    let name = "Birds"
    let address = begin.count + end.count + sst.count + 12 + name.count
    var bound = dword(address) + [0, 0, UInt8(name.count), 0]
    bound += Array(name.utf8)
    var bytes = begin + record(0x85, bound) + sst + end
    bytes += record(0x809, word(0x600) + word(0x10) + Array(repeating: 0, count: 12))
    bytes += record(0x200, dword(0) + dword(5) + word(0) + word(4) + word(0))
    func cell(_ row: Int, _ col: Int) -> [UInt8] { word(row) + word(col) + word(0) }
    bytes += record(0xfd, cell(0, 0) + dword(0))
    bytes += record(0xfd, cell(0, 1) + dword(1))
    bytes += record(0x27e, cell(1, 0) + dword(42 * 4 + 2))
    bytes += record(0x27e, cell(1, 1) + dword(375 * 4 + 3))
    bytes += record(0x27e, cell(1, 2) + dword(-3 * 4 + 2))
    bytes += record(0x27e, cell(1, 3) + dword(0x40040000))
    bytes += record(0xbd, cell(2, 0) + dword(10) + word(0) + dword(14) + word(1))
    let numeric = dword(0) + dword(0x40080000)
    bytes += record(0x0203, cell(3, 0) + numeric)
    bytes += record(0x06, cell(3, 1) + numeric + Array(repeating: 0, count: 8))
    bytes += record(0x205, cell(3, 2) + [1, 0])
    bytes += record(0x204, cell(3, 3) + word(3) + [0] + Array("Yes".utf8))
    bytes += end
    return Data(bytes)
}

private func compound(mini: Bool) -> Data {
    let book = workbook()
    var bytes = Data(repeating: 0, count: 512 * (mini ? 5 : 11))
    func put(_ index: Int, _ v: [UInt8]) { bytes.replaceSubrange(index..<index + v.count, with: v) }
    put(0, [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1])
    put(24, word(62) + word(3) + word(65534) + word(9) + word(6))
    put(44, dword(1) + dword(1))
    put(56, dword(4096) + dword(mini ? 3 : -2) + dword(mini ? 1 : 0))
    put(68, dword(-2))
    put(76, dword(0))
    put(80, Array(repeating: 255, count: 944))
    put(512, dword(-3) + dword(-2))
    if mini {
        put(520, dword(-2) + dword(-2))
        put(2048, Array(repeating: 255, count: 512))
        for i in 0..<8 { put(2048 + 4 * i, dword(i == 7 ? -2 : i + 1)) }
    } else {
        for i in 2..<10 { put(512 + 4 * i, dword(i == 9 ? -2 : i + 1)) }
    }
    func entry(_ index: Int, _ name: String, _ type: UInt8, _ sector: Int, _ length: Int) {
        put(index, wide(name))
        put(index + 64, word(2 * name.utf16.count + 2) + [type, 1])
        put(index + 116, dword(sector) + dword(length))
    }
    entry(1024, "Root Entry", 5, mini ? 2 : -2, mini ? 512 : 0)
    entry(1152, "Workbook", 2, mini ? 0 : 2, mini ? book.count : 4096)
    put(1536, Array(book))
    return bytes
}

struct BinaryTableTests {
    @Test(arguments: [false, true]) func opensBothStreamSizes(_ mini: Bool) throws {
        let data = compound(mini: mini)
        let book = try BinaryTable.read(data)
        let sheet = try #require(book.sheets.first)
        #expect(sheet.name == "Birds")
        #expect(sheet.rows == 5 && sheet.columns == 4)
        #expect(sheet.cells[0] == ["野鳥", "Count", "", ""])
        #expect(sheet.cells[1] == ["42", "3.75", "-3", "2.5"])
        #expect(sheet.cells[2] == ["2", "3", "", ""])
        #expect(sheet.cells[3] == ["3", "3", "TRUE", "Yes"])
        #expect(!book.notices.isEmpty)
        var file = MapFile()
        var image = Picture(owner: nil, key: "png", frame: .zero)
        image.workbook = "book"
        file.resources["book"] = data
        #expect(try file.table(for: image) == book)
        image.sourceKey = "new"
        image.editor = DrawingKind.table.rawValue
        file.resources["new"] = try TableBook().encoded()
        #expect(try file.table(for: image) == TableBook())
    }

    @Test func damagedChainsAndRecords() throws {
        for size in [0, 7, 500, 999, 2048] {
            #expect(throws: (any Error).self) { try BinaryTable.read(Data(repeating: 0, count: size)) }
        }
        for (offset, value) in [
            (48, 33), (60, 18), (516, 1), (520, 2), (76, 12), (64, 3), (1152 + 116, 500), (2048, 0), (1536, 0),
            (1538, 65535),
        ] {
            var file = compound(mini: true)
            file.replaceSubrange(offset..<(offset + 4), with: dword(value))
            #expect(throws: (any Error).self) { try BinaryTable.read(file) }
        }
        var data = compound(mini: false)
        data.replaceSubrange(520..<524, with: dword(2))
        #expect(throws: MapError.invalidFile) { try BinaryTable.read(data) }
        let image = Picture(owner: nil, key: "missing", frame: .zero)
        #expect(throws: MapError.missingResource) { try MapFile().table(for: image) }
    }
}
