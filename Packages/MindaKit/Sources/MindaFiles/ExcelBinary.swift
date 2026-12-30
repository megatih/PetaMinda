import Foundation
import MindaCore

/// One editable BIFF8 sheet. All user text, including a leading equals
/// sign, is stored in the shared string table. No formulas are emitted.
extension OfficeSheet {
    func xls() throws -> Data {
        var strings = ExcelStrings()
        for row in rows {
            for case .text(let value) in row.values where !value.isEmpty { strings.include(value) }
        }
        var book = OfficeBytes()
        book.beginBIFF(5)
        book.record(0xe1, 1200)
        book.record(0xc1, 0)
        book.record(0xe2)
        book.record(0x5c) {
            $0.u16(0); $0.u8(0); $0.bytes(Data(repeating: 32, count: 109))
        }
        book.record(0x42, 1200)
        book.record(0x161, 0)
        book.record(0x13d, 1)
        book.record(0x3d, 0, 0, 16200, 10500, 0x38, 0, 0, 1, 600)
        book.record(0x40, 0)
        book.record(0x8d, 0)
        book.record(0x22, 0)
        book.record(0x0e, 1)
        book.record(0x1b7, 0)
        book.record(0xda, 0)
        book.font(options.bodyFont)
        book.font(options.headingFont, bold: true)
        book.font(options.headingFont, bold: true, header: true)
        book.font(options.bodyFont)
        // Required default style slots. Cell XFs start at 15.
        for _ in 0..<15 { book.cellFormat(style: true) }
        book.cellFormat()
        book.cellFormat(font: 2, background: 8)
        book.cellFormat(font: 1, background: 9)
        for level in 0...7 { book.cellFormat(indent: level) }
        book.record(0x293, 0x8000, 0xff00)
        book.record(0x92) { out in
            out.u16(56)
            out.u32(0x00524817)
            out.u32(0x00edf4db)
            // Retain common colors in the other palette slots.
            let values = [
                0xff0000, 0x00ff00, 0x0000ff, 0xffff00, 0xff00ff, 0x00ffff,
                0x800000, 0x008000, 0x000080, 0x808000, 0x800080, 0x008080, 0xc0c0c0, 0x808080,
            ]
            for i in 0..<54 {
                let rgb = values[i % values.count]
                out.u8(rgb >> 16); out.u8(rgb >> 8); out.u8(rgb); out.u8(0)
            }
        }
        book.record(0x160, 0)
        let position = book.count + 4
        book.record(0x85) {
            $0.u32(0); $0.u16(0); $0.shortText("Ideas")
        }
        book.record(0x8c, 1, 1)
        try strings.write(to: &book)
        book.record(0x0a)
        book.patch32(at: position, with: book.count)
        try worksheet(&book, strings: strings)
        return try CompoundWriter.encode(["Workbook": book.data])
    }

    private func worksheet(_ out: inout OfficeBytes, strings: ExcelStrings) throws {
        out.beginBIFF(0x10)
        let index = out.count + 4
        out.record(0x20b) { o in
            o.u32(0); o.u32(0); o.u32(rows.count); o.u32(0)
            o.zeros(4 * ((rows.count + 31) / 32))
        }
        out.record(0x0d, 1)
        out.record(0x0c, 100)
        out.record(0x0f, 1)
        out.record(0x11, 0)
        out.record(0x10) { $0.f64(0.001) }
        out.record(0x5f, 1)
        out.record(0x2a, 0)
        out.record(0x2b, 0)
        out.record(0x82, 1)
        let levels = rows.map(\.level).max() ?? 0
        out.record(0x80, levels > 0 ? 29 + 12 * levels : 0, 0, levels > 0 ? levels + 1 : 0, 0)
        out.record(0x225, 0, 320)
        out.record(0x81, 0x0581)
        out.record(0x14)
        out.record(0x15)
        out.record(0x83, 1)
        out.record(0x84, 0)
        for side in 0x26...0x29 { out.record(side) { $0.f64(0.4) } }
        out.record(0xa1) { o in
            for number in [9, 100, 1, 1, 0, 0, 600, 600] { o.u16(number) }
            o.f64(0.2); o.f64(0.2); o.u16(1)
        }
        out.patch32(at: index + 12, with: out.count)
        out.record(0x55, 10)
        for (col, width) in widths.enumerated() {
            out.record(0x7d, col, col, 256 * width, 15, 2, 0)
        }
        out.record(0x200) { o in
            o.u32(0); o.u32(rows.count); o.u16(0); o.u16(widths.count); o.u16(0)
        }
        for base in stride(from: 0, to: rows.count, by: 32) {
            try Task.checkCancellation()
            let span = base..<min(base + 32, rows.count)
            let start = out.count
            for r in span {
                let row = rows[r]
                out.record(0x208, r, 0, row.values.count, row.height * 20, 0, 0, 0x0140 | row.level, 0)
            }
            var previous = start + 20
            var offsets = [Int]()
            for r in span {
                let row = rows[r]
                offsets.append(out.count - previous)
                previous = out.count
                for (c, cell) in row.values.enumerated() {
                    let style = r == 0 ? 16 : (row.section ? 17 : (18 + (c == 1 ? row.level : 0)))
                    switch cell {
                    case .text(let value):
                        guard let id = strings.index[value], !value.isEmpty else {
                            out.record(0x201, r, c, style); continue
                        }
                        out.record(0xfd) { o in
                            o.u16(r); o.u16(c); o.u16(style); o.u32(id)
                        }
                    case .number(let value):
                        guard let number = Double(value), number.isFinite else { throw MapError.invalidFile }
                        out.record(0x203) { o in
                            o.u16(r); o.u16(c); o.u16(style); o.f64(number)
                        }
                    }
                }
            }
            let bytes = out.count - start
            out.patch32(at: index + 16 + base / 32 * 4, with: out.count)
            out.record(0xd7) { o in
                o.u32(bytes); for offset in offsets { o.u16(offset) }
            }
        }
        out.record(0x23e, 0x06b4, 0, 0, 64, 0, 0, 0, 0, 0)
        out.record(0x1d) { o in
            o.u8(3); o.u16(0); o.u16(0); o.u16(0); o.u16(1); o.u16(0); o.u16(0); o.u16(0)
        }
        out.record(0x0a)
    }
}

private extension OfficeBytes {
    mutating func record(_ type: Int, _ words: Int...) {
        u16(type); u16(words.count * 2)
        for v in words { u16(v) }
    }
    mutating func record(_ type: Int, build: (inout Self) -> Void) {
        var buffer = Self()
        build(&buffer)
        u16(type); u16(buffer.count); bytes(buffer.data)
    }
    mutating func beginBIFF(_ type: Int) {
        record(0x0809, 0x600, type, 0x0dbb, 1997, 0x41, 0, 6, 0)
    }
    mutating func shortText(_ s: String) {
        u8(s.utf16.count); u8(1); text(s)
    }
    mutating func font(_ name: String, bold: Bool = false, header: Bool = false) {
        record(0x31) { font in
            font.u16(header ? 240 : 220)
            font.u16(bold ? 1 : 0)
            font.u16(header ? 0x41 : 0x7fff)
            font.u16(bold ? 700 : 400)
            font.u16(0)
            font.u8(0); font.u8(2); font.u8(1); font.u8(0)
            font.shortText(name.utf16.count > 31 ? "Arial" : name)
        }
    }
    mutating func cellFormat(style: Bool = false, font: Int = 0, background: Int? = nil, indent: Int = 0) {
        record(0xe0) { o in
            o.u16(font); o.u16(0); o.u16(style ? 0xfff5 : 1)
            o.u8(0x18 | (indent > 0 ? 1 : 0)); o.u8(0)
            o.u8(indent); o.u8(style ? 0 : 0xfc)
            o.u32(0); o.u32(background == nil ? 0 : 1 << 26)
            o.u16((background ?? 64) | (65 << 7))
        }
    }
}

private struct ExcelStrings {
    var index = [String: Int]()
    var names = [String]()
    var count = 0
    mutating func include(_ name: String) {
        count += 1
        if index[name] == nil { index[name] = names.count; names.append(name) }
    }

    func write(to out: inout OfficeBytes) throws {
        let group = max(8, names.count / 128 + 1)
        var extra = OfficeBytes()
        extra.u16(group)
        var part = OfficeBytes()
        part.u32(count); part.u32(names.count)
        var type = 0xfc
        func flush() {
            out.u16(type); out.u16(part.count); out.bytes(part.data)
            part = OfficeBytes()
            type = 0x3c
        }
        for (number, value) in names.enumerated() {
            if number % 512 == 0 { try Task.checkCancellation() }
            // Keep the string header and the first complete scalar together.
            if part.count > 8224 - 7 { flush() }
            if number.isMultiple(of: group) {
                extra.u32(out.count + 4 + part.count); extra.u16(part.count + 4); extra.u16(0)
            }
            part.u16(value.utf16.count); part.u8(1)
            for unit in value.utf16 {
                let required = (0xd800...0xdbff).contains(unit) ? 4 : 2
                if part.count + required > 8224 { flush(); part.u8(1) }
                part.u16(Int(unit))
            }
        }
        flush()
        out.u16(0xff); out.u16(extra.count); out.bytes(extra.data)
    }
}
