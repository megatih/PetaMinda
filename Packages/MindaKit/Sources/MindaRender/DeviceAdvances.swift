import CoreText
import Foundation

/// Optional integer advances for an installed TrueType face, indexed by glyph.
/// No font data is stored in the document or transferred between computers.
struct DeviceAdvances {
    private let widths: [UInt8]

    init?(_ font: CTFont, pixels: Int) {
        guard pixels > 0 && pixels <= 255,
            let data = CTFontCopyTable(font, CTFontTableTag(kCTFontTableHdmx), []) as Data?
        else { return nil }
        self.init(data, pixels: pixels, count: CTFontGetGlyphCount(font))
    }

    init?(_ table: Data, pixels: Int, count: Int) {
        guard table.count >= 8, (1...65535).contains(count), (1...255).contains(pixels) else { return nil }
        let start = table.startIndex
        func word(_ offset: Int) -> Int {
            Int(table[start + offset]) * 256 + Int(table[start + offset + 1])
        }
        let rows = word(2)
        let stride = 65536 * word(4) + word(6)
        guard word(0) == 0, rows > 0, rows <= 256, stride >= count + 2, stride.isMultiple(of: 4),
            stride <= (table.count - 8) / rows
        else { return nil }
        for i in 0..<rows {
            let row = start + 8 + i * stride
            if Int(table[row]) == pixels {
                widths = Array(table[(row + 2)..<(row + 2 + count)])
                return
            }
        }
        return nil
    }

    subscript(_ glyph: CGGlyph) -> CGFloat? {
        let index = Int(glyph)
        return index < widths.count ? CGFloat(widths[index]) : nil
    }
}
