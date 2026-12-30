import CoreGraphics
import Foundation
import MindaCore
import Testing
@testable import MindaRender

struct LegacyArtTests {
    // Synthetic minimal SOF0. The two full-rate planes carry brightness and coverage.
    let frame: [UInt8] = [255, 192, 0, 20, 8, 0, 16, 0, 16, 4, 1, 34, 0, 2, 17, 1, 3, 17, 1, 4, 34, 0]
    @Test func colorAndAlpha() throws {
        let pixels = Data([255, 128, 128, 0, 180, 128, 128, 255, 76, 85, 255, 128])
        let converted = try #require(LegacyJPEG.convert(pixels, width: 3, height: 1, stride: 12))
        #expect(Array(converted.prefix(8)) == [255, 255, 255, 0, 180, 180, 180, 255])
        #expect(converted[8] >= 253 && converted[9] < 2 && converted[10] < 2 && converted[11] == 128)
        #expect(LegacyJPEG.convert(Data(), width: 1, height: 2, stride: 2) == nil)
    }

    @Test func distinguishesStandardCMYK() {
        let prefix: [UInt8] = [255, 216]
        #expect(LegacyJPEG.hasAlphaPlanes(Data(prefix + frame)))
        for signature: [UInt8] in [
            [255, 238, 0, 7, 65, 100, 111, 98, 101], [255, 226, 0, 5, 73, 67, 67], [255, 219, 255, 255],
            [255, 225, 0, 1], [255, 218],
        ] {
            #expect(!LegacyJPEG.hasAlphaPlanes(Data(prefix + signature + frame)))
        }
        for i in 0..<frame.count { #expect(!LegacyJPEG.hasAlphaPlanes(Data(prefix + frame.prefix(i)))) }
        #expect(!LegacyJPEG.hasAlphaPlanes(Data([137, 80, 78, 71])))
        var standard = frame
        standard[11] = 17
        #expect(!LegacyJPEG.hasAlphaPlanes(Data(prefix + standard)))
    }

    @Test func centralArtFitsContentArea() {
        let area = CGRect(x: 20, y: 30, width: 200, height: 120)
        let art = MapImage.fit(CGSize(width: 160, height: 160), in: area)
        #expect(art == CGRect(x: 60, y: 30, width: 120, height: 120))
        #expect(
            MapImage.fit(CGSize(width: 300, height: 150), in: area)
                == CGRect(x: 20, y: 40, width: 200, height: 100))
    }
}
