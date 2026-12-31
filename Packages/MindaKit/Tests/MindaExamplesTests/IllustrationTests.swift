import CoreGraphics
import Foundation
import MindaCore
import MindaRender
import Testing
@testable import MindaExamples

struct IllustrationTests {
    @Test func illustrationCredits() throws {
        let catalog = try ExampleCatalog.bundled()
        for topic in catalog.topics {
            let credit = topic.illustrationCredit
            #expect(credit.title == topic.title && credit.alternative == topic.alt)
            #expect(credit.notice == topic.credit && credit.notice.contains("CC BY-SA 4.0"))
        }
        let topic = try #require(catalog.topics.first)
        let map = try topic.makeMap()
        let key = try #require(map.map.pictures.first?.key)
        #expect(map.map.artworkCredits[key] == topic.illustrationCredit)
    }

    @Test func independentCutouts() throws {
        let artwork = ExampleIllustration.allCases
        #expect(artwork.count == 60)
        #expect(artwork.filter(\.featured).count == 12)
        #expect(ExampleIllustration(rawValue: "../unknown") == nil)
        for item in artwork {
            try autoreleasepool {
                let bytes = try item.png()
                #expect(bytes.count <= 4 * 1024 * 1024)
                let decoded = try #require(MapImage.decode(bytes))
                #expect(decoded.width == decoded.height)
                #expect((512...2048).contains(decoded.width))
                try checkAlpha(decoded, key: item.rawValue)
            }
        }
        let first = try ExampleIllustration.assignments.png()
        #expect(try ExampleIllustration.assignments.png() == first)
    }

    private func checkAlpha(_ image: CGImage, key: String) throws {
        let side = 200
        let context = try #require(
            CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8,
                bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        let bytes = try #require(context.data?.assumingMemoryBound(to: UInt8.self))
        var inside = 0, clipped = 0
        for i in 0..<(side * side) where bytes[i * 4 + 3] > 128 {
            let x = i % side, y = i / side
            if x == 0 || y == 0 || x == side - 1 || y == side - 1 { clipped += 1 }
            inside += 1
        }
        #expect(clipped == 0, "\(key) clipped on \(clipped) pixels")
        #expect((7200...34000).contains(inside), "\(key) has \(inside) solid pixels")
    }
}
