import CoreGraphics
import CoreText
import Foundation
import MindaGeometry

/// A color strike is positioned using the same Core Text run and transform as
/// its neighboring outlines. The image exists only in the display list.
struct GlyphImage {
    let image: CGImage
    let frame: CGRect
    var matrix = CGAffineTransform.identity

    func placed(_ transform: CGAffineTransform) -> GlyphImage {
        var copy = self
        copy.matrix = matrix.concatenating(transform)
        return copy
    }

    var graphic: Graphic {
        let center = frame.center.applying(matrix)
        let size = CGSize(
            width: frame.width * hypot(matrix.a, matrix.b),
            height: frame.height * hypot(matrix.c, matrix.d))
        return .picture(image, CGRect(center: center, size: size), atan2(matrix.b, matrix.a))
    }
}

/// Color glyph fonts can supply bitmap strikes in place of Bézier outlines.
/// Render once at a fixed em size, independent of the source document’s font
/// size. Repeated uses of the same glyph can then share a single SVG image.
struct ColorGlyphs {
    private var strikes: [String: [CGGlyph: GlyphImage]] = [:]

    mutating func image(_ glyph: CGGlyph, font: CTFont, face: String) -> GlyphImage? {
        let nominal: CGFloat = 92
        let scale = CTFontGetSize(font) / nominal
        let toPoints = CGAffineTransform(scaleX: scale, y: scale)
        if let strike = strikes[face]?[glyph] { return strike.placed(toPoints) }
        let raster = CTFontCreateCopyWithAttributes(font, nominal, nil, nil)
        var key = glyph
        let box = CTFontGetBoundingRectsForGlyphs(raster, .horizontal, &key, nil, 1)
        guard !box.isEmpty, box.width <= 160, box.height <= 160, box.minX.isFinite, box.minY.isFinite else {
            return nil
        }
        let frame = box.insetBy(dx: -2, dy: -2).integral
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: Int(frame.width), height: Int(frame.height),
                bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        var origin = CGPoint(x: -frame.minX, y: -frame.minY)
        context.textMatrix = .identity
        CTFontDrawGlyphs(raster, &key, &origin, 1, context)
        guard let image = context.makeImage() else { return nil }
        let strike = GlyphImage(image: image, frame: frame)
        strikes[face, default: [:]][glyph] = strike
        return strike.placed(toPoints)
    }
}
