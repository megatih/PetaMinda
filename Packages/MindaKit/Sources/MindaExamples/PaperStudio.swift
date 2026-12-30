import CoreGraphics
import Foundation
import MindaCore

/// Pigments, in sRGB. Each print has a warm light side and a deeper cool edge.
enum Pigment: UInt32 {
    case night = 0x11273B, ink = 0x1E4058, denim = 0x1B609B, sea = 0x0F7086
    case teal = 0x117477, pine = 0x104C50, jade = 0x32A094, frost = 0x9BD6D1
    case sky = 0x6FB9D6, ice = 0xCFEBEB, pear = 0xCDCE58, olive = 0x6F9445
    case green = 0x437C4E, leaf = 0xA1BE60, lime = 0xE0DF8B, sand = 0xF6D293
    case milk = 0xFFFAE6, ivory = 0xFFE8B7, ochre = 0xDB882B, sun = 0xFFC449
    case flame = 0xF88434, coral = 0xF05736, rose = 0xED897E, brick = 0xAF3726
    case terracotta = 0xD56640, wood = 0xA7562C, umber = 0x693523, plum = 0x583355
    case iris = 0x7062A9, lilac = 0xB797D0, berry = 0xAA4466, slate = 0x55616A

    func color(light: CGFloat = 0) -> CGColor {
        func component(_ shift: Int) -> CGFloat {
            let c = CGFloat((rawValue >> shift) & 255) / 255
            return light < 0 ? c * (1 + light) : c + (1 - c) * light
        }
        return CGColor(srgbRed: component(16), green: component(8), blue: component(0), alpha: 1)
    }
}

enum PaperEdge {
    case l(CGFloat, CGFloat)
    case q(CGFloat, CGFloat, CGFloat, CGFloat)
    case c(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
}

/// A two hundred point square artboard. The origin is at the upper left.
/// All paint stays local to the bitmap, including the texture.
struct PaperStudio {
    private let port: CGContext
    private let space: CGColorSpace
    private static let side = 768

    init() throws {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let port = CGContext(
                data: nil, width: Self.side, height: Self.side, bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        self.space = space
        self.port = port
        port.translateBy(x: 0, y: CGFloat(Self.side))
        let scale = CGFloat(Self.side) / 200
        port.scaleBy(x: scale, y: -scale)
        port.setLineJoin(.round)
        port.setLineCap(.round)
    }

    // A single deterministic translucent grain tile for all of the illustrations.
    private static let grain: CGImage? = {
        let size = 384
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: size, height: size, bitsPerComponent: 8,
                bytesPerRow: size * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                    | CGBitmapInfo.byteOrder32Big.rawValue),
            let bytes = context.data?.assumingMemoryBound(to: UInt8.self)
        else { return nil }
        var seed: UInt32 = 137
        for index in stride(from: 0, to: size * size * 4, by: 4) {
            seed = seed &* 1664525 &+ 1013904223
            let opacity = UInt8((seed >> 23) & 31)
            let tint: UInt8 = seed >> 31 == 0 ? opacity : 0
            bytes[index] = tint
            bytes[index + 1] = tint
            bytes[index + 2] = tint
            bytes[index + 3] = opacity
        }
        return context.makeImage()
    }()

    func proof() throws -> CGImage {
        guard let grain = Self.grain else { throw MapError.limitExceeded }
        port.saveGState()
        port.setBlendMode(.sourceAtop)
        port.interpolationQuality = .medium
        port.draw(grain, in: CGRect(x: 0, y: 0, width: 200, height: 200))
        port.setAlpha(0.7)
        port.draw(grain, in: CGRect(x: 0, y: 0, width: 100, height: 100), byTiling: true)
        port.restoreGState()
        guard let image = port.makeImage() else { throw MapError.invalidFile }
        return image
    }

    private func paint(_ color: Pigment, _ path: CGPath) {
        let rect = path.boundingBoxOfPath
        guard rect.width > 2, rect.height > 2,
            let gradient = CGGradient(
                colorsSpace: space,
                colors: [color.color(light: 0.14), color.color(), color.color(light: -0.21)] as CFArray,
                locations: [0, 0.4, 1])
        else {
            port.setFillColor(color.color())
            port.addPath(path)
            port.fillPath()
            return
        }
        port.saveGState()
        port.addPath(path)
        port.clip()
        port.drawLinearGradient(
            gradient, start: CGPoint(x: rect.minX, y: rect.minY),
            end: CGPoint(x: rect.maxX, y: rect.maxY), options: [.drawsAfterEndLocation, .drawsBeforeStartLocation])
        port.restoreGState()
    }

    private func trace(_ color: Pigment, _ width: CGFloat, _ path: CGPath) {
        port.setStrokeColor(color.color())
        port.setLineWidth(width)
        port.addPath(path)
        port.strokePath()
    }

    private func path(_ x: CGFloat, _ y: CGFloat, _ edges: [PaperEdge]) -> CGMutablePath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: x, y: y))
        for edge in edges {
            switch edge {
            case .l(let a, let b): path.addLine(to: CGPoint(x: a, y: b))
            case .q(let a, let b, let c, let d):
                path.addQuadCurve(to: CGPoint(x: c, y: d), control: CGPoint(x: a, y: b))
            case .c(let a, let b, let c, let d, let e, let f):
                path.addCurve(
                    to: CGPoint(x: e, y: f), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
            }
        }
        return path
    }

    func cut(_ color: Pigment, _ x: CGFloat, _ y: CGFloat, _ edges: PaperEdge...) {
        let shape = path(x, y, edges)
        shape.closeSubpath()
        paint(color, shape)
    }

    func draw(_ color: Pigment, _ width: CGFloat, _ x: CGFloat, _ y: CGFloat, _ edges: PaperEdge...) {
        trace(color, width, path(x, y, edges))
    }

    func line(_ color: Pigment, _ width: CGFloat, _ ax: CGFloat, _ ay: CGFloat, _ bx: CGFloat, _ by: CGFloat) {
        draw(color, width, ax, ay, .l(bx, by))
    }

    func box(_ color: Pigment, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat = 0) {
        let rect = CGRect(x: x, y: y, width: w, height: h)
        let r = min(radius, min(w, h) / 2)
        paint(color, CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
    }

    func oval(_ color: Pigment, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) {
        paint(
            color, CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), transform: nil))
    }

    func disc(_ color: Pigment, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
        oval(color, x, y, radius, radius)
    }

    func ring(_ color: Pigment, _ width: CGFloat, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
        trace(
            color, width,
            CGPath(
                ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius),
                transform: nil))
    }

    func arc(
        _ color: Pigment, _ width: CGFloat, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ start: CGFloat,
        _ end: CGFloat
    ) {
        let p = CGMutablePath()
        p.addArc(
            center: CGPoint(x: x, y: y), radius: r, startAngle: start * .pi / 180, endAngle: end * .pi / 180,
            clockwise: false)
        trace(color, width, p)
    }

    /// Place a detail drawn around a local origin using a clockwise angle.
    func at(_ x: CGFloat, _ y: CGFloat, _ degrees: CGFloat = 0, _ scale: CGFloat = 1, _ detail: () -> Void) {
        port.saveGState()
        port.translateBy(x: x, y: y)
        port.rotate(by: degrees * .pi / 180)
        port.scaleBy(x: scale, y: scale)
        detail()
        port.restoreGState()
    }

    func fade(_ alpha: CGFloat, _ detail: () -> Void) {
        port.saveGState()
        port.setAlpha(alpha)
        detail()
        port.restoreGState()
    }

    func cropOval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ detail: () -> Void) {
        port.saveGState()
        port.addEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
        port.clip()
        detail()
        port.restoreGState()
    }
}
