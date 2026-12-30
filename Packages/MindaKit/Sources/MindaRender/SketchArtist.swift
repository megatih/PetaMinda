import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// The canvas and the saved rendering share a top-left origin and the same marks.
public enum SketchArtist {
    public static func png(_ sketch: Sketch, scale: CGFloat = 2) throws -> Data {
        try sketch.validate()
        let width = sketch.size.width * scale, height = sketch.size.height * scale
        guard (1...8192).contains(width), (1...8192).contains(height), width * height <= 32_000_000,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let cg = CGContext(
                data: nil, width: Int(ceil(width)), height: Int(ceil(height)), bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        cg.translateBy(x: 0, y: height)
        cg.scaleBy(x: scale, y: -scale)
        guard draw(sketch, in: cg), let image = cg.makeImage() else { throw MapError.invalidFile }
        return try MapImage.encode(image)
    }

    public static func bounds(_ mark: SketchMark) -> CGRect {
        guard let first = mark.points.first else { return .null }
        var frame = CGRect(origin: first, size: .zero)
        for point in mark.points.dropFirst() { frame = frame.union(CGRect(origin: point, size: .zero)) }
        let outset =
            switch mark.tool {
            case .text, .image: CGFloat.zero
            case .spray: mark.paint.width * 3
            case .brush, .eraser: mark.paint.width * 1.5
            default: mark.paint.width / 2
            }
        return frame.insetBy(dx: -outset, dy: -outset)
    }

    public static func pick(in sketch: Sketch, at point: CGPoint) -> UUID? {
        for item in sketch.marks.reversed() where bounds(item).insetBy(dx: -5, dy: -5).contains(point) {
            switch item.tool {
            case .text, .image: return item.id
            case .spray:
                if item.points.contains(where: { $0.distance(to: point) <= item.paint.width * 3 + 5 }) {
                    return item.id
                }
            default:
                let shape = path(item)
                if item.paint.fill != nil, shape.contains(point) { return item.id }
                if item.points.count == 1
                    || shape.copy(
                        strokingWithWidth: width(item) + 10, lineCap: .round, lineJoin: .round, miterLimit: 2
                    ).contains(point)
                {
                    return item.id
                }
            }
        }
        return nil
    }

    static func width(_ item: SketchMark) -> CGFloat {
        item.paint.width * (item.tool == .brush || item.tool == .eraser ? 3 : 1)
    }
    private static func path(_ mark: SketchMark) -> CGPath {
        let shape = CGMutablePath()
        guard let a = mark.points.first, let b = mark.points.last else { return shape }
        let rect = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
        switch mark.tool {
        case .ellipse: shape.addEllipse(in: rect)
        case .rectangle: shape.addRect(rect)
        case .brush:
            shape.move(to: a)
            if mark.points.count > 2 {
                for i in 1..<(mark.points.count - 1) {
                    let here = mark.points[i]
                    let next = mark.points[i + 1]
                    shape.addQuadCurve(to: here.interpolate(to: next, fraction: 0.5), control: here)
                }
            }
            shape.addLine(to: b)
        default:
            shape.addLines(between: mark.points)
            if mark.tool == .polygon { shape.closeSubpath() }
        }
        return shape
    }

    @discardableResult
    public static func draw(_ sketch: Sketch, in cg: CGContext) -> Bool {
        cg.saveGState()
        let region = CGRect(origin: .zero, size: sketch.size)
        cg.clip(to: region)
        if let paper = sketch.paper { cg.setFillColor(.mapColor(paper)); cg.fill(region) }
        cg.beginTransparencyLayer(in: region, auxiliaryInfo: nil)
        cg.setLineJoin(.round)
        cg.setLineCap(.round)
        var success = true
        let type = TypeLayout()
        for mark in sketch.marks where !mark.points.isEmpty {
            cg.saveGState()
            defer { cg.restoreGState() }
            let ink = CGColor.mapColor(mark.paint.stroke)
            cg.setAlpha(mark.paint.opacity)
            cg.setFillColor(ink)
            cg.setStrokeColor(ink)
            cg.setLineWidth(width(mark))
            switch mark.tool {
            case .select: continue
            case .image:
                if let data = mark.image, let image = MapImage.decode(data, longestSide: 2048) {
                    Graphic.picture(image, bounds(mark), 0).draw(in: cg)
                } else {
                    success = false
                }
            case .text:
                var style = IdeaStyle()
                style.fontSize = mark.paint.fontSize
                style.fontFamily = mark.paint.family
                style.bold = mark.paint.bold
                style.italic = mark.paint.italic
                style.alignment = "left"
                let outline = type.box(mark.text, style: style, rect: bounds(mark)) { $0.graphic.draw(in: cg) }
                cg.addPath(outline)
                cg.fillPath()
            case .spray:
                var phase = CGFloat(mark.seed % 1000) / 100
                let radius = max(0.6, mark.paint.width * 0.12)
                for point in mark.points {
                    for step in 1...8 {
                        phase += 2.399963
                        let r = sqrt(CGFloat(step)) * mark.paint.width
                        cg.fillEllipse(
                            in: CGRect(
                                x: point.x + r * cos(phase) - radius, y: point.y + r * sin(phase) - radius,
                                width: 2 * radius, height: 2 * radius))
                    }
                }
            default:
                if mark.tool == .eraser { cg.setBlendMode(.clear) }
                if mark.points.count == 1, let dot = mark.points.first {
                    let diameter = width(mark)
                    cg.fillEllipse(in: CGRect(center: dot, size: CGSize(width: diameter, height: diameter)))
                } else {
                    cg.addPath(path(mark))
                    if let fill = mark.paint.fill, [.ellipse, .rectangle, .polygon].contains(mark.tool) {
                        cg.setFillColor(.mapColor(fill))
                        cg.drawPath(using: .fillStroke)
                    } else {
                        cg.strokePath()
                    }
                }
            }
        }
        cg.endTransparencyLayer()
        cg.restoreGState()
        return success
    }
}
