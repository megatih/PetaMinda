import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// Original 32-point illustrations. Geometry remains vector at all display scales.
struct MarkerDrawing {
    private(set) var parts = [Graphic]()
    let writer: TypeLayout
    var bounds: CGRect { parts.reduce(.null) { $0.union($1.bounds) } }

    init(_ marker: MapMarker, writer: TypeLayout) {
        self.writer = writer
        compose(marker)
    }

    func draw(in context: CGContext, rect: CGRect) {
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width / 32, y: rect.height / 32)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for part in parts { part.draw(in: context) }
        context.restoreGState()
    }

    let white = "#FFFFFF", night = "#20334C", gray = "#748696", pale = "#E7EFF1"
    let teal = "#0E9E97", blue = "#229BDA", sky = "#49BCF6", navy = "#2066AC"
    let grass = "#8ACB20", green = "#519F21", lime = "#C5E935"
    let gold = "#FDC632", peach = "#FFBF90", brown = "#855142", tan = "#D39960"
    let red = "#DE3E36", orange = "#F18B25", rose = "#F4716B", violet = "#845DCB"

    mutating func paint(_ path: CGPath, _ fill: String, _ stroke: String? = nil, _ width: CGFloat = 1) {
        let border = stroke.map { CGColor.mapColor($0) }
        parts.append(.shape(path, .mapColor(fill), border, stroke == nil ? 0 : width))
    }

    mutating func oval(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: String, _ border: String? = nil,
        _ width: CGFloat = 1
    ) {
        paint(CGPath(ellipseIn: CGRect(x: x, y: y, width: w, height: h), transform: nil), color, border, width)
    }

    mutating func box(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat, _ color: String,
        _ border: String? = nil, _ width: CGFloat = 1
    ) {
        paint(
            CGPath(
                roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: radius, cornerHeight: radius,
                transform: nil), color, border, width)
    }

    func path(_ xy: [CGFloat], close: Bool) -> CGPath {
        let points = stride(from: 0, to: xy.count - 1, by: 2).map { CGPoint(x: xy[$0], y: xy[$0 + 1]) }
        return .path(points, close: close)
    }

    mutating func fill(_ xy: [CGFloat], _ color: String, _ border: String? = nil, _ width: CGFloat = 1) {
        paint(path(xy, close: true), color, border, width)
    }

    mutating func line(_ xy: [CGFloat], _ color: String, _ width: CGFloat = 2) {
        parts.append(.line(path(xy, close: false), .mapColor(color), width, false))
    }

    mutating func text(_ title: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: String) {
        var style = IdeaStyle()
        style.fontFamily = "Arial-BoldMT"
        style.fontSize = 22
        let shape = writer.box(title, style: style, rect: CGRect(x: -4, y: -4, width: 170, height: 48))
        let bounds = shape.boundingBoxOfPath
        let scale = min(w / max(1, bounds.width), h / max(1, bounds.height))
        let offset = CGAffineTransform(translationX: x + w / 2, y: y + h / 2)
            .scaledBy(x: scale, y: scale).translatedBy(x: -bounds.midX, y: -bounds.midY)
        let output = CGMutablePath()
        output.addPath(shape, transform: offset)
        paint(output, color)
    }

    mutating func rosette(
        _ count: Int, _ radius: CGFloat, _ notch: CGFloat, _ color: String, _ border: String, _ phase: CGFloat = 0
    ) {
        var polygon = [CGFloat]()
        for index in 0..<(count * 2) {
            let angle = CGFloat(index) * (.pi / CGFloat(count)) - .pi / 2 + phase
            let distance = index.isMultiple(of: 2) ? radius : notch
            polygon += [16 + distance * cos(angle), 16 + distance * sin(angle)]
        }
        fill(polygon, color, border)
    }
}

extension MapMarker {
    public func image(side: Int = 64) throws -> CGImage {
        guard (1...2048).contains(side), let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        context.translateBy(x: 0, y: CGFloat(side))
        context.scaleBy(x: 1, y: -1)
        MarkerDrawing(self, writer: TypeLayout()).draw(
            in: context, rect: CGRect(x: 0, y: 0, width: side, height: side))
        guard let result = context.makeImage() else { throw MapError.invalidFile }
        return result
    }
}
