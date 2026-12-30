import CoreGraphics
import Foundation
import MindaCore
import MindaExamples
import MindaRender

func illustrationSheet() throws -> CGImage {
    let side = 192, width = side * 10, height = side * 6
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw MapError.limitExceeded }
    context.setFillColor(CGColor(srgbRed: 1, green: 0.986, blue: 0.956, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.interpolationQuality = .high
    for (index, item) in ExampleIllustration.allCases.enumerated() {
        try autoreleasepool {
            guard let image = MapImage.decode(try item.png()) else { throw MapError.invalidFile }
            let rect = CGRect(x: index % 10 * side, y: height - (index / 10 + 1) * side, width: side, height: side)
            context.draw(image, in: rect.insetBy(dx: 6, dy: 6))
        }
    }
    guard let image = context.makeImage() else { throw MapError.limitExceeded }
    return image
}
