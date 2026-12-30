import Foundation
import MindaCore

extension MapFile {
    public func table(for picture: Picture) throws -> TableBook {
        if picture.sourceType == .table { return try TableBook.read(source(for: picture)) }
        guard let key = picture.workbook, let bytes = resources[key] else { throw MapError.missingResource }
        return try BinaryTable.read(bytes)
    }
}

/// A bounded data adapter for BIFF8 tables. Preserve the source workbook in
/// the package. A saved table edit creates a separate native source.
public enum BinaryTable {
    public static func read(_ data: Data) throws -> TableBook {
        let file = try CompoundFile(data)
        let content = try file.read(["Workbook", "Book"])
        let stream = BinaryBlock(content)
        var sheets = [(index: Int, title: String)]()
        var strings = [String]()
        try records(stream, from: 0) { type, record in
            switch type {
            case 0x85:
                guard sheets.count < 16 else { throw MapError.limitExceeded }
                guard try record.byte(5) == 0 else { return }
                let name = try record.string(8, length: record.byte(6), wide: record.byte(7) & 1 == 1)
                sheets.append((try record.int(0), name))
            case 0xfc: strings = try shared(record)
            case 0x2f: throw MapError.unsupportedVersion
            default: break
            }
        }
        guard !sheets.isEmpty else { throw MapError.invalidFile }
        var book = TableBook()
        book.sheets.removeAll()
        book.notices = [
            "Values imported from an Excel workbook. Original styling, charts and formulas remain in the attached source."
        ]
        for (offset, name) in sheets {
            book.sheets.append(try sheet(stream, from: offset, name: name, strings: strings))
            try book.validate()
        }
        return book
    }

    private static func records(_ data: BinaryBlock, from start: Int, body: (Int, BinaryBlock) throws -> Void)
        throws
    {
        guard try data.word(start) == 0x0809, try data.word(start + 4) == 0x600 else {
            throw MapError.unsupportedVersion
        }
        var index = start
        var budget = 150_000
        while index < data.count {
            budget -= 1
            guard budget > 0 else { throw MapError.limitExceeded }
            let type = try data.word(index), size = try data.word(index + 2)
            let record = try data.slice(index + 4, size)
            if type == 10 { return }
            try body(type, record)
            index += 4 + size
        }
        throw MapError.invalidFile
    }

    private static func shared(_ record: BinaryBlock) throws -> [String] {
        let count = try record.int(4)
        guard count <= 65536 else { throw MapError.limitExceeded }
        var offset = 8
        var result = [String]()
        for _ in 0..<count {
            let length = try record.word(offset), flags = try record.byte(offset + 2)
            offset += 3
            let runs = flags & 8 == 0 ? 0 : try record.word(offset)
            if flags & 8 != 0 { offset += 2 }
            let extended = flags & 4 == 0 ? 0 : try record.int(offset)
            if flags & 4 != 0 { offset += 4 }
            let wide = flags & 1 != 0
            result.append(try record.string(offset, length: length, wide: wide))
            offset += length * (wide ? 2 : 1) + 4 * runs + extended
            guard offset <= record.count else { throw MapError.unsupportedVersion }
        }
        return result
    }

    private static func number(_ value: Double) -> String {
        value.isFinite ? String(format: "%.15g", value) : "#NUM!"
    }
    private static func compact(_ bits: Int) -> String {
        let value =
            bits & 2 == 0
            ? Double(bitPattern: UInt64(bits & 0xffff_fffc) << 32)
            : Double(Int32(bitPattern: UInt32(bits)) >> 2)
        return number(bits & 1 == 1 ? value / 100 : value)
    }

    private static func sheet(_ data: BinaryBlock, from start: Int, name: String, strings: [String]) throws
        -> GridSheet
    {
        var rows = 1, columns = 1
        var entries = [CellAddress: String]()
        func put(_ row: Int, _ column: Int, _ cell: String) throws {
            guard row < GridSheet.maximumRows, column < GridSheet.maximumColumns else {
                throw MapError.limitExceeded
            }
            rows = max(row + 1, rows)
            columns = max(column + 1, columns)
            entries[CellAddress(row, column)] = cell.hasPrefix("=") || cell.hasPrefix("'") ? "'" + cell : cell
        }
        try records(data, from: start) { type, record in
            if type == 0x200 {
                rows = max(try record.int(4), rows)
                columns = max(try record.word(10), columns)
                return
            }
            guard [0xfd, 0x27e, 0x203, 0x204, 0x205, 0xbd, 0x06].contains(type) else { return }
            let row = try record.word(0), column = try record.word(2)
            switch type {
            case 0xfd:
                let index = try record.int(6)
                guard strings.indices.contains(index) else { throw MapError.invalidFile }
                try put(row, column, strings[index])
            case 0x27e: try put(row, column, compact(record.int(6)))
            case 0xbd:
                let last = try record.word(record.count - 2)
                guard last >= column, last < GridSheet.maximumColumns, record.count == 6 + (last - column + 1) * 6
                else { throw MapError.invalidFile }
                for c in column...last { try put(row, c, compact(record.int(6 + 6 * (c - column)))) }
            case 0x204:
                try put(row, column, record.string(9, length: record.word(6), wide: record.byte(8) & 1 == 1))
            case 0x205:
                try put(row, column, record.byte(7) == 0 ? (record.byte(6) == 1 ? "TRUE" : "FALSE") : "#VALUE!")
            default:
                if type == 0x06, try record.word(12) == 0xffff {
                    try put(row, column, "#VALUE!")
                } else {
                    try put(row, column, number(record.double(6)))
                }
            }
        }
        guard rows <= GridSheet.maximumRows, columns <= GridSheet.maximumColumns else {
            throw MapError.limitExceeded
        }
        var grid = GridSheet(name: name, rows: rows, columns: columns)
        grid.header = false
        for (spot, text) in entries { grid[spot.row, spot.column] = text }
        return grid
    }
}
