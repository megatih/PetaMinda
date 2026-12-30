import CoreGraphics
import Foundation
import ImageIO

/// Some early writers encoded a fourth coverage plane alongside luminance
/// and subsampled chroma. ImageIO exposes the four samples in a CMYK image.
/// Restrict this repair to an untagged, interleaved legacy sampling layout.
enum LegacyJPEG {
    static func hasAlphaPlanes(_ data: Data) -> Bool {
        let bytes = [UInt8](data.prefix(256 * 1024))
        guard bytes.starts(with: [255, 216]) else { return false }
        var offset = 2
        while offset + 4 <= bytes.count, bytes[offset] == 255 {
            let marker = bytes[offset + 1]
            let size = Int(bytes[offset + 2]) * 256 + Int(bytes[offset + 3])
            guard size >= 2, size <= bytes.count - offset - 2 else { return false }
            if marker == 192 {
                return size == 20 && bytes[offset + 4] == 8
                    && bytes[(offset + 9)..<(offset + 22)].elementsEqual([
                        4, 1, 34, 0, 2, 17, 1, 3, 17, 1, 4, 34, 0,
                    ])
            }
            guard marker == 219 || marker == 196 || marker == 221 else { return false }
            offset += size + 2
        }
        return false
    }

    static func convert(_ data: Data, width: Int, height: Int, stride: Int) -> Data? {
        guard (1...16384).contains(width), (1...16384).contains(height),
            stride >= width * 4, data.count / stride >= height,
            width * height <= 16_777_216
        else { return nil }
        var result = Data(count: width * height * 4)
        data.withUnsafeBytes { (source: UnsafeRawBufferPointer) in
            result.withUnsafeMutableBytes { (target: UnsafeMutableRawBufferPointer) in
                for y in 0..<height {
                    for x in 0..<width {
                        let src = stride * y + x * 4
                        let dst = (width * y + x) * 4
                        let value = Double(source[src])
                        let blue = Double(source[src + 1]) - 128
                        let red = Double(source[src + 2]) - 128
                        target[dst] = UInt8(clamping: Int((value + 1.402 * red).rounded()))
                        target[dst + 1] = UInt8(
                            clamping: Int((value - 0.344136 * blue - 0.714136 * red).rounded()))
                        target[dst + 2] = UInt8(clamping: Int((value + 1.772 * blue).rounded()))
                        target[dst + 3] = source[src + 3]
                    }
                }
            }
        }
        return result
    }

    static func corrected(_ image: CGImage, data: Data) -> CGImage? {
        guard image.colorSpace?.model == .cmyk, image.bitsPerComponent == 8,
            image.bitsPerPixel == 32, hasAlphaPlanes(data),
            let raw = image.dataProvider?.data,
            let rgba = convert(raw as Data, width: image.width, height: image.height, stride: image.bytesPerRow),
            let provider = CGDataProvider(data: rgba as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        return CGImage(
            width: image.width, height: image.height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: 4 * image.width, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
