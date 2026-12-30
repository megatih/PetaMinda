import CoreGraphics
import Foundation
import MindaGeometry

/// Keep thin embedded rules visible even when a fractional paper origin
/// moves a bitmap between pixels. This path is only used for small previews.
struct PictureSampler {
    let bytes: Data
    let area: CGRect

    private static let limit = 4_194_304

    private static func valid(_ w: Int, _ h: Int) -> Bool {
        (1...8192).contains(w) && (1...8192).contains(h) && w * h <= limit
    }

    static func image(_ data: Data, width: Int, height: Int) -> CGImage? {
        guard valid(width, height), data.count == width * height * 4,
            let provider = CGDataProvider(data: data as CFData),
            let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: 4 * width, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    init?(_ image: CGImage, in rect: CGRect, angle: CGFloat) {
        let w = image.width, h = image.height
        guard Self.valid(w, h), !rect.isEmpty, angle.isFinite,
            abs(rect.midX) < 1e9, abs(rect.midY) < 1e9
        else { return nil }
        let pivot = rect.center
        let c = cos(angle), s = sin(angle)
        let extents = CGSize(
            width: abs(c) * rect.width + abs(s) * rect.height,
            height: abs(s) * rect.width + abs(c) * rect.height)
        guard extents.width <= 8192, extents.height <= 8192 else { return nil }
        let scope = CGRect(center: pivot, size: extents).integral
        let width = Int(scope.width), height = Int(scope.height)
        guard Self.valid(width, height), let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let input = context.data?.assumingMemoryBound(to: UInt8.self)
        else { return nil }
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let sx = CGFloat(w) / rect.width, sy = CGFloat(h) / rect.height
        var data = Data(count: width * height * 4)
        withExtendedLifetime(context) {
            data.withUnsafeMutableBytes { (dst: UnsafeMutableRawBufferPointer) in
                for row in 0..<height {
                    let dy = scope.minY + CGFloat(row) + 0.5 - pivot.y
                    for column in 0..<width {
                        let dx = scope.minX + CGFloat(column) + 0.5 - pivot.x
                        let u = (c * dx + s * dy) * sx + CGFloat(w) / 2
                        let v = (c * dy - s * dx) * sy + CGFloat(h) / 2
                        if u < 0 || v < 0 || u >= CGFloat(w) || v >= CGFloat(h) { continue }
                        let x = max(0, u - 0.5), y = max(0, v - 0.5)
                        let left = Int(x), top = Int(y)
                        let fx = x - CGFloat(left), fy = y - CGFloat(top)
                        let a = 4 * (top * w + left)
                        let b = left < w - 1 ? a + 4 : a
                        let next = top < h - 1 ? w * 4 : 0
                        let index = 4 * (row * width + column)
                        for channel in 0..<4 {
                            let upper = CGFloat(input[a + channel]) * (1 - fx) + CGFloat(input[b + channel]) * fx
                            let lower =
                                CGFloat(input[a + next + channel]) * (1 - fx) + CGFloat(input[b + next + channel])
                                * fx
                            let value = upper * (1 - fy) + lower * fy
                            dst[index + channel] = UInt8(clamping: Int(value + 0.5))
                        }
                    }
                }
            }
        }
        bytes = data
        area = scope
    }

    var image: CGImage? { Self.image(bytes, width: Int(area.width), height: Int(area.height)) }
}
