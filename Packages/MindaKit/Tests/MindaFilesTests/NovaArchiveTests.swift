import Foundation
import MindaCore
import Testing
import zlib
@testable import MindaFiles

struct NovaArchiveTests {
    func tar(_ contents: Data, path: String = "Lesson/Contents.xml", type: UInt8 = 48) -> Data {
        var bytes = Data(repeating: 0, count: 512)
        func write(_ text: String, _ position: Int) {
            bytes.replaceSubrange(position..<(position + text.utf8.count), with: text.utf8)
        }
        write(path, 0)
        write(String(format: "%011o", contents.count), 124)
        bytes[156] = type
        write("        ", 148)
        let sum = bytes.reduce(0) { $0 + Int($1) }
        write(String(format: "%06o", sum), 148)
        bytes[154] = 0
        bytes.append(contents)
        bytes.append(Data(repeating: 0, count: (512 - contents.count % 512) % 512))
        return bytes
    }
    func gzip(_ content: Data) -> Data {
        // One stored block allows corruptions of gzip and tar to be tested separately.
        let length = UInt16(content.count)
        var output = Data([31, 139, 8, 0, 0, 0, 0, 0, 0, 3, 1])
        func number<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { output.append(contentsOf: $0) }
        }
        number(length)
        number(~length)
        output.append(content)
        let checksum = content.withUnsafeBytes {
            crc32(0, $0.bindMemory(to: UInt8.self).baseAddress, UInt32(content.count))
        }
        number(UInt32(checksum))
        number(UInt32(content.count))
        return output
    }
    @Test func nova() throws {
        func label(_ text: String) -> String {
            "<enclosedTextArea><NMGraphic><text><NSAttributedString><string>\(text)</string></NSAttributedString></text></NMGraphic></enclosedTextArea>"
        }
        let body = Data(
            """
            <document><maps><map><NMMap><root><NMMapBranch>\(label("Maps"))
            <children><NMMapBranch>\(label("Paths"))
            <attachedTextArray><item><NMAttachedText><text><NSAttributedString><string>Watch</string></NSAttributedString></text></NMAttachedText></item></attachedTextArray>
            <hyperlinks><hyperlink><NMHyperlink><linkURL>https://example.org</linkURL></NMHyperlink></hyperlink></hyperlinks>
            </NMMapBranch></children></NMMapBranch></root></NMMap></map></maps></document>
            """.utf8)
        let ending = Data(repeating: 0, count: 1024)
        let valid = tar(body) + ending
        for data in [gzip(valid), body] {
            let result = try OutlineReader.read(data, pathExtension: "nmind")
            #expect(result.format == .novaMind)
            let items = result.file.map.ideas
            #expect(items.map(\.title) == ["Maps", "Paths"] && items.last?.parent == items.first?.id)
            #expect(items.last?.content.note?.text == "Watch" && items.last?.content.links.first?.kind == .web)
        }
        var damaged = valid
        damaged[148] += 1
        for bad in [
            damaged, tar(body, path: "../Contents.xml") + ending, tar(body, type: 50) + ending,
            tar(body) + valid, Data(valid.prefix(100)), tar(body, path: "Other.xml") + ending,
        ] {
            #expect(throws: (any Error).self) { try OutlineReader.read(gzip(bad), pathExtension: "nmind") }
        }
        var broken = gzip(valid)
        broken[broken.count - 7] ^= 1
        #expect(throws: MapError.invalidFile) { try OutlineReader.read(broken, pathExtension: "nmind") }
        #expect(throws: MapError.limitExceeded) { try NovaArchive.contents(gzip(valid), limit: 480) }
        #expect(throws: MapError.limitExceeded) { try NovaArchive.contents(gzip(valid), limit: valid.count - 1) }
    }
}
