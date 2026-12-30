import Foundation
import MindaCore

extension OfficeBytes {
    /// MS-PPT and OfficeArt share a 4-bit version, 12-bit instance and
    /// 32-bit payload length. A container is version 15.
    mutating func atom(
        _ type: Int, _ version: Int = 0, _ instance: Int = 0, _ payload: (inout Self) -> Void = { _ in }
    ) {
        var buffer = Self()
        payload(&buffer)
        header(type, version, instance, buffer.count)
        bytes(buffer.data)
    }
    mutating func header(_ type: Int, _ version: Int, _ instance: Int, _ length: Int) {
        u16(instance << 4 | version)
        u16(type); u32(length)
    }
    static func bgr(_ color: String) -> Int {
        guard let value = Int(color, radix: 16) else { return 0 }
        return ((value & 255) << 16) | (value & 0xff00) | ((value >> 16) & 255)
    }
    mutating func textCollection(_ options: OfficeOptions) {
        atom(1010, 15) { info in
            info.atom(2005, 15) { fonts in
                let names = [options.bodyFont, options.headingFont, "Hiragino Sans"]
                for (i, name) in names.enumerated() {
                    fonts.atom(4023, 0, i) { f in
                        let s = name.utf16.count > 31 ? "Arial" : name
                        f.text(s); f.zeros(64 - f.count)
                        f.u8(i == 2 ? 128 : 0); f.u8(0); f.u8(0); f.u8(0x20)
                    }
                }
            }
            info.atom(4009) {
                $0.u32(2); $0.u16(0x409)
            }
            info.masterStyle(4)
        }
    }
    mutating func masterStyle(_ type: Int) {
        atom(4003, 0, type) { o in
            o.u16(1)
            o.paragraph()
            o.characters(size: type == 0 ? 40 : 18, bold: type == 0, color: "18394A")
        }
    }

    private mutating func paragraph() {
        // No bullets, flush leading, no extra paragraph spacing.
        u32(0x6801); u16(0); u16(0); u16(0); u16(0)
    }
    private mutating func characters(size: Int, bold: Bool, color: String) {
        u32(0x0027_0001)
        u16(bold ? 1 : 0); u16(bold ? 1 : 0); u16(2)
        u16(size); u32(0xfe00_0000 | Self.bgr(color))
    }
    mutating func clientText(_ label: SlideBox.Text, type: Int) {
        // Text in an ordinary shape is a complete, editable text story.
        // An additional unit covers the final paragraph mark.
        atom(0xf00d, 15) { box in
            box.atom(3999) { $0.u32(type) }
            let value = label.value.replacingOccurrences(of: "\r\n", with: "\r").replacingOccurrences(
                of: "\n", with: "\r")
            guard !value.isEmpty else { return }
            box.atom(4000) { $0.text(value) }
            let count = value.utf16.count + 1
            box.atom(4001) { props in
                props.u32(count); props.u16(0); props.paragraph()
                props.u32(count)
                props.characters(size: label.size, bold: label.bold, color: label.color)
            }
        }
    }
}
