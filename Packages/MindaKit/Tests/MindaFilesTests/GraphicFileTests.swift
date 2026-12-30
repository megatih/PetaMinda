import CoreGraphics
import Foundation
import MindaCore
import MindaRender
import Testing
@testable import MindaFiles

struct GraphicFileTests {
    @Test func conversions() throws {
        let original = try OfficeDocumentTests().example()
        let scene = try Artwork(original)
        var options = ArtworkSize()
        options.pixels = 640
        for format in GraphicFormat.allCases {
            let result = try GraphicFile.write(scene, format: format, size: options)
            switch format {
            case .png, .jpg: #expect(MapImage.decode(result.data)?.width == 640)
            case .pdf: #expect(result.data.starts(with: Data("%PDF-".utf8)))
            case .svg, .svgz:
                let xml = try format == .svg ? result.data : Gzip.decoded(result.data)
                let root = try XMLTree.read(xml)
                #expect(root.part("title")?.text == original.map.title)
                let copy = try GraphicFile.write(scene, format: format, size: options, embed: false)
                let archive = try MapArchive.unpack(copy.data)
                #expect(archive.count == 2 && archive["Map." + format.rawValue] != nil)
            }
        }
    }
    @Test func gzip() throws {
        let value = Data((0..<600_000).map { UInt8(truncatingIfNeeded: $0) })
        let packed = try Gzip.encoded(value)
        #expect(try Gzip.decoded(packed) == value)
        #expect(throws: MapError.limitExceeded) { try Gzip.decoded(packed, limit: 30) }
        #expect(throws: (any Error).self) { try Gzip.decoded(packed.dropLast(1)) }
    }
}
