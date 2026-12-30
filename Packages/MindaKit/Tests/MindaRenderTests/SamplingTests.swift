import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct PictureSamplingTests {
    @Test func linearInPremultipliedColor() throws {
        let pixels = Data([255, 0, 0, 255, 0, 0, 0, 0, 0, 255, 0, 255, 0, 0, 255, 255])
        let source = try #require(PictureSampler.image(pixels, width: 2, height: 2))
        #expect(PictureSampler.image(Data(), width: 1, height: 1) == nil)
        let rect = CGRect(x: 0, y: 0, width: 2, height: 2)
        let original = try #require(PictureSampler(source, in: rect, angle: 0))
        #expect(original.area == rect)
        #expect(original.bytes == pixels)
        let shifted = try #require(PictureSampler(source, in: rect.offsetBy(dx: 0.25, dy: 0), angle: 0))
        #expect(shifted.area.width == 3)
        #expect(shifted.bytes[4] == 64 && shifted.bytes[7] == 64)
        #expect(shifted.bytes[8] == 0 && shifted.bytes[11] == 0)
        let turned = try #require(PictureSampler(source, in: rect, angle: .pi / 2))
        let x = Int(-turned.area.origin.x), y = Int(-turned.area.origin.y)
        let first = 4 * (y * Int(turned.area.width) + x)
        #expect(turned.bytes[first + 1] == 255)
        #expect(PictureSampler(source, in: .zero, angle: 0) == nil)
        #expect(PictureSampler(source, in: rect, angle: .nan) == nil)
        #expect(PictureSampler(source, in: CGRect(x: 0, y: 0, width: 1e9, height: 2), angle: 0) == nil)
    }
}
