import CoreGraphics
import Foundation
import MindaGeometry

/// Keep thin embedded rules visible even when a fractional paper origin
/// moves a bitmap between pixels. For live reductions, restore the coverage
/// of details a two-by-two sample cannot see.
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

    private typealias Pixel = SIMD4<UInt8>
    // Keep half-steps stable when camera transforms differ by an ULP.
    private static let epsilon = 1e-8

    /// Average premultiplied color over a source-aligned rectangle. Integrate
    /// the partial texels on all four edges as well as those fully covered.
    private struct Footprint {
        let start: CGFloat
        let end: CGFloat
        let indices: Range<Int>

        init(center: CGFloat, pitch: CGFloat, count: Int) {
            start = max(0, center - pitch * 0.5)
            end = min(CGFloat(count), center + pitch * 0.5)
            indices = Int(start)..<Int(ceil(end))
        }

        func weight(_ i: Int) -> CGFloat {
            min(end, CGFloat(i + 1)) - max(start, CGFloat(i))
        }
    }

    private static func linear(
        _ input: UnsafePointer<UInt8>, width: Int, height: Int, u: CGFloat, v: CGFloat, rounding: CGFloat
    ) -> Pixel {
        let x = max(0, u - 0.5), y = max(0, v - 0.5)
        let left = Int(x), top = Int(y)
        let fx = x - CGFloat(left), fy = y - CGFloat(top)
        let a = 4 * (top * width + left)
        let b = left < width - 1 ? a + 4 : a
        let next = top < height - 1 ? width * 4 : 0
        var pixel = Pixel()
        for channel in 0..<4 {
            let upper = CGFloat(input[a + channel]) * (1 - fx) + CGFloat(input[b + channel]) * fx
            let lower = CGFloat(input[a + next + channel]) * (1 - fx) + CGFloat(input[b + next + channel]) * fx
            let value = upper * (1 - fy) + lower * fy
            pixel[channel] = UInt8(clamping: Int(value + rounding))
        }
        return pixel
    }

    private static func average(
        _ source: UnsafePointer<UInt8>, stride: Int, x: Footprint, y: Footprint
    ) -> Pixel {
        var coverage = SIMD4<Double>(repeating: 0)
        let pixels = UnsafeRawPointer(source)
        for row in y.indices {
            let dy = y.weight(row)
            for column in x.indices {
                let color = pixels.loadUnaligned(fromByteOffset: (row * stride + column) * 4, as: Pixel.self)
                coverage += SIMD4<Double>(color) * Double(x.weight(column) * dy)
            }
        }
        let area = Double((x.end - x.start) * (y.end - y.start))
        return Pixel(clamping: SIMD4<Int>(coverage / area + (0.5 + epsilon)))
    }

    private static func recoveringLines(_ original: Data, covered: inout Data, width: Int, height: Int) {
        // Recover only coverage absent from the immediate neighborhood.
        // If the center samples already straddle an ink edge, their range
        // includes the wide-filter value. Keep that edge unchanged.
        covered.withUnsafeMutableBytes { (target: UnsafeMutableRawBufferPointer) in
            original.withUnsafeBytes { (input: UnsafeRawBufferPointer) in
                for row in 0..<height {
                    if row.isMultiple(of: 32), Task.isCancelled { return }
                    let up = row > 0 ? width : 0, down = row < height - 1 ? width : 0
                    for column in 0..<width {
                        let n = row * width + column
                        let at = n * 4
                        let center = input.loadUnaligned(fromByteOffset: at, as: Pixel.self)
                        let mean = target.loadUnaligned(fromByteOffset: at, as: Pixel.self)
                        if center == mean { continue }
                        var low = center, high = center
                        func add(_ i: Int) {
                            let next = input.loadUnaligned(fromByteOffset: 4 * i, as: Pixel.self)
                            low = pointwiseMin(low, next)
                            high = pointwiseMax(high, next)
                        }
                        add(n - up)
                        add(n + down)
                        if column > 0 { add(n - 1) }
                        if column + 1 < width { add(n + 1) }
                        // low <= center <= high. Each channel stays in
                        // 0...255, even with unchecked vector operations.
                        let gain = pointwiseMax(high, mean) &- high
                        let loss = low &- pointwiseMin(low, mean)
                        let result = (center &+ gain) &- loss
                        let pixel = pointwiseMin(result, Pixel(repeating: result[3]))
                        target.storeBytes(of: pixel, toByteOffset: at, as: Pixel.self)
                    }
                }
            }
        }
    }

    init?(_ image: CGImage, in rect: CGRect, angle: CGFloat, filterReduction: Bool = false) {
        guard Self.valid(image.width, image.height), !rect.isEmpty, angle.isFinite,
            rect.width.isFinite, rect.height.isFinite,
            abs(rect.midX) < 1e9, abs(rect.midY) < 1e9
        else { return nil }
        if filterReduction, Task.isCancelled { return nil }
        let w = image.width, h = image.height
        let pivot = rect.center
        let c = cos(angle), s = sin(angle)
        let extents = CGSize(
            width: abs(c) * rect.width + abs(s) * rect.height,
            height: abs(s) * rect.width + abs(c) * rect.height)
        guard extents.width <= 8192, extents.height <= 8192 else { return nil }
        let scope = CGRect(center: pivot, size: extents).integral
        let width = Int(scope.width), height = Int(scope.height)
        guard Self.valid(width, height), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        guard
            let context = CGContext(
                data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let input = context.data?.assumingMemoryBound(to: UInt8.self)
        else { return nil }
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let sx = CGFloat(w) / rect.width, sy = CGFloat(h) / rect.height
        guard sx.isFinite, sy.isFinite else { return nil }
        let reduction = filterReduction && (sx > 2 + Self.epsilon || sy > 2 + Self.epsilon)
        // Keep work bounded on extremely elongated, anisotropically scaled images.
        if reduction, max(CGFloat(w), rect.width) * max(CGFloat(h), rect.height) > CGFloat(Self.limit) * 4 {
            return nil
        }
        let rounding: CGFloat = reduction ? 0.5 + CGFloat(Self.epsilon) : 0.5
        var data = Data(count: width * height * 4)
        var covered = Data(count: reduction ? data.count : 0)
        withExtendedLifetime(context) {
            covered.withUnsafeMutableBytes { (area: UnsafeMutableRawBufferPointer) in
                data.withUnsafeMutableBytes { (dst: UnsafeMutableRawBufferPointer) in
                    for row in 0..<height {
                        if filterReduction, row.isMultiple(of: 32), Task.isCancelled { return }
                        let dy = scope.minY + CGFloat(row) + 0.5 - pivot.y
                        for column in 0..<width {
                            let dx = scope.minX + CGFloat(column) + 0.5 - pivot.x
                            let u = (c * dx + s * dy) * sx + CGFloat(w) / 2
                            let v = (c * dy - s * dx) * sy + CGFloat(h) / 2
                            if u < 0 || v < 0 || u >= CGFloat(w) || v >= CGFloat(h) { continue }
                            let index = 4 * (row * width + column)
                            let color = Self.linear(input, width: w, height: h, u: u, v: v, rounding: rounding)
                            dst.storeBytes(of: color, toByteOffset: index, as: Pixel.self)
                            if reduction {
                                let average = Self.average(
                                    input, stride: w, x: Footprint(center: u, pitch: sx, count: w),
                                    y: Footprint(center: v, pitch: sy, count: h))
                                area.storeBytes(of: average, toByteOffset: index, as: Pixel.self)
                            }
                        }
                    }
                }
            }
        }
        if filterReduction, Task.isCancelled { return nil }
        if reduction {
            Self.recoveringLines(data, covered: &covered, width: width, height: height)
            if Task.isCancelled { return nil }
            bytes = covered
        } else {
            bytes = data
        }
        area = scope
    }

    var image: CGImage? { Self.image(bytes, width: Int(area.width), height: Int(area.height)) }
}
