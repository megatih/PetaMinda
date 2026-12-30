import CoreGraphics
import Foundation
import ImageIO
import MindaCore
import MindaGeometry
import UniformTypeIdentifiers

public extension CGColor {
    static func mapColor(_ code: String, alpha: CGFloat = 1) -> CGColor {
        let value = UInt32(code.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        return CGColor(
            srgbRed: CGFloat((value >> 16) & 255) / 255,
            green: CGFloat((value >> 8) & 255) / 255, blue: CGFloat(value & 255) / 255,
            alpha: code == "none" ? 0 : alpha)
    }
}

extension CGPath {
    static func path(_ points: [CGPoint], close: Bool = false) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points)
        if close { path.closeSubpath() }
        return path
    }
}

/// Core Graphics can hand a mutable subclass to an API accepting CGPath.
/// Copy before crossing isolation domains. Only this immutable snapshot
/// escapes. Swift checks the other fields in every drawing command.
struct FrozenPath: @unchecked Sendable {
    let value: CGPath

    init(_ source: CGPath) {
        value = source.copy() ?? CGPath(rect: .zero, transform: nil)
    }
}

enum Graphic: Sendable {
    case shape(FrozenPath, CGColor, CGColor?, CGFloat)
    case line(FrozenPath, CGColor, CGFloat, Bool)
    case patterned(FrozenPath, CGColor, CGFloat, LinePattern)

    static func shape(_ path: CGPath, _ fill: CGColor, _ stroke: CGColor? = nil, _ width: CGFloat = 0) -> Self {
        .shape(FrozenPath(path), fill, stroke, width)
    }

    static func line(_ path: CGPath, _ ink: CGColor, _ width: CGFloat, _ dashed: Bool) -> Self {
        .line(FrozenPath(path), ink, width, dashed)
    }

    static func patterned(_ path: CGPath, _ ink: CGColor, _ width: CGFloat, _ pattern: LinePattern) -> Self {
        .patterned(FrozenPath(path), ink, width, pattern)
    }

    case picture(CGImage, CGRect, CGFloat)
    case marker(MarkerDrawing, CGRect)

    var bounds: CGRect {
        switch self {
        case .marker(_, let rect): return rect
        case let .shape(path, _, _, width), let .line(path, _, width, _), let .patterned(path, _, width, _):
            return path.value.boundingBoxOfPath.insetBy(dx: -width / 2, dy: -width / 2)
        case let .picture(_, rect, angle):
            let affine = CGAffineTransform(translationX: rect.midX, y: rect.midY)
                .rotated(by: angle).translatedBy(x: -rect.midX, y: -rect.midY)
            return rect.applying(affine)
        }
    }

    func draw(in context: CGContext) {
        switch self {
        case let .marker(figure, rect): figure.draw(in: context, rect: rect)
        case let .shape(path, paint, stroke, width):
            context.addPath(path.value)
            context.setFillColor(paint)
            if let stroke, width > 0 {
                context.setStrokeColor(stroke)
                context.setLineWidth(width)
                context.drawPath(using: .fillStroke)
            } else {
                context.fillPath()
            }
        case let .patterned(path, ink, width, pattern):
            let unit = max(0.1, width)
            let lengths = pattern.dashes(unit)
            context.setLineWidth(unit)
            context.setStrokeColor(ink)
            context.setLineDash(phase: 0, lengths: lengths)
            context.addPath(path.value)
            context.strokePath()
            context.setLineDash(phase: 0, lengths: [])
        case let .line(path, ink, width, dashed):
            context.addPath(path.value)
            context.setStrokeColor(ink)
            context.setLineWidth(max(width, 0.1))
            if dashed { context.setLineDash(phase: 0, lengths: [5 * width, 3 * width]) }
            context.strokePath()
            if dashed { context.setLineDash(phase: 0, lengths: []) }
        case let .picture(image, rect, angle):
            context.saveGState()
            context.translateBy(x: rect.midX, y: rect.midY)
            context.rotate(by: angle)
            context.scaleBy(x: 1, y: -1)
            context.draw(image, in: CGRect(center: .zero, size: rect.size))
            context.restoreGState()
        }
    }
}

public enum MapImage {
    static func fit(_ size: CGSize, in box: CGRect) -> CGRect {
        guard size.width > 0, size.height > 0 else { return box }
        let factor = min(box.width / size.width, box.height / size.height)
        return CGRect(center: box.center, size: CGSize(width: size.width * factor, height: size.height * factor))
    }

    public static func decode(_ data: Data, longestSide: Int = 4096, legacy: Bool = false) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
            let w = properties[kCGImagePropertyPixelWidth as String] as? Int,
            let h = properties[kCGImagePropertyPixelHeight as String] as? Int,
            w > 0, h > 0, w <= 100_000, h <= 100_000, w * h <= 100_000_000
        else { return nil }
        if legacy, w * h <= 16_777_216, max(w, h) <= longestSide, LegacyJPEG.hasAlphaPlanes(data),
            let raw = CGImageSourceCreateImageAtIndex(source, 0, nil),
            let corrected = LegacyJPEG.corrected(raw, data: data)
        {
            return corrected
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: min(max(w, h), longestSide),
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    public static func encode(_ image: CGImage, type: UTType = .png) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else {
            throw MapError.invalidFile
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw MapError.invalidFile }
        return data as Data
    }
}

extension MapScene {
    public func image(
        size: CGSize = CGSize(width: 1200, height: 800), padding: CGFloat = 30,
        transparent: Bool = false, camera: Camera? = nil
    ) throws -> CGImage {
        guard size.width >= 1, size.height >= 1, size.width <= 16384, size.height <= 16384,
            size.width * size.height <= 100_000_000,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        if !transparent {
            context.setFillColor(paper)
            context.fill(CGRect(origin: .zero, size: size))
        }
        let fit = camera ?? Camera.fitted(to: bounds, size: size, padding: padding, maximumScale: 32)
        draw(in: context, camera: fit)
        guard let image = context.makeImage() else { throw MapError.invalidFile }
        return image
    }

    public func png(size: CGSize = CGSize(width: 1200, height: 800), padding: CGFloat = 30) throws -> Data {
        try MapImage.encode(image(size: size, padding: padding))
    }
}
