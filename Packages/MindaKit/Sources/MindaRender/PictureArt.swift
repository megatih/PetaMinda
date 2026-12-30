import CoreGraphics
import CoreText
import Foundation
import MindaCore
import MindaGeometry

extension MapMarker {
    public var category: String {
        switch rawValue.split(separator: ".").first {
        case "calendarweek", "calendar": "Calendar"
        case "people", "emotions": "People"
        case "symbols", "flags", "numbers": "Signs"
        case "places", "transport": "Places"
        case "hardware", "multimedia": "Technology"
        case "finance": "Finance"
        case "documents": "Documents"
        default: "Work and Study"
        }
    }

    public func image(side: Int) -> CGImage? {
        guard let context = MapImage.surface(side) else { return nil }
        context.translateBy(x: 0, y: CGFloat(side))
        context.scaleBy(x: 1, y: -1)
        let drawing = MarkerDrawing(self)
        drawing.draw(in: context, rect: CGRect(x: 0, y: 0, width: side, height: side))
        return context.makeImage()
    }
}

extension MapImage {
    static func surface(_ side: Int) -> CGContext? {
        guard (1...2048).contains(side), let color = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: color,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    public static func emoji(_ text: String, side: Int = 144) -> CGImage? {
        guard text.utf8.count <= 128, text.count == 1, let context = surface(side) else { return nil }
        let font = CTFontCreateWithName("AppleColorEmoji" as CFString, CGFloat(side) * 0.77, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let bounds = CTLineGetBoundsWithOptions(line, [])
        context.textPosition = CGPoint(x: CGFloat(side) * 0.5 - bounds.midX, y: CGFloat(side) * 0.5 - bounds.midY)
        CTLineDraw(line, context)
        return context.makeImage()
    }
}

struct BackdropLayer {
    let image: CGImage
    let style: MapBackdrop
    func draw(_ cg: CGContext, area: CGRect) {
        guard style.opacity > 0, !area.isEmpty else { return }
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.clip(to: area)
        cg.setAlpha(style.opacity)
        let size = CGSize(width: image.width, height: image.height)
        switch style.mode {
        case .fit: Graphic.picture(image, MapImage.fit(size, in: area), 0).draw(in: cg)
        case .stretch: Graphic.picture(image, area, 0).draw(in: cg)
        case .fill:
            let factor = max(area.width / size.width, area.height / size.height)
            let rect = CGRect(
                center: area.center, size: CGSize(width: size.width * factor, height: size.height * factor))
            Graphic.picture(image, rect, 0).draw(in: cg)
        case .tile:
            cg.translateBy(x: area.minX, y: area.minY)
            cg.scaleBy(x: 1, y: -1)
            let rect = CGRect(
                x: 0, y: 0, width: style.tileSize, height: max(1, style.tileSize * size.height / size.width))
            cg.draw(image, in: rect, byTiling: true)
        }
    }
}

struct PictureTarget {
    let id: String
    let frame: CGRect
    let angle: CGFloat
    let layer: Int
    func contains(_ point: CGPoint) -> Bool {
        let local = CGPoint(x: point.x - frame.midX, y: point.y - frame.midY).applying(
            CGAffineTransform(rotationAngle: -angle))
        return abs(local.x) <= frame.width / 2 && abs(local.y) <= frame.height / 2
    }
}

extension MapScene {
    public func picture(at point: CGPoint) -> String? {
        pictureOrder.last { $0.contains(point) || pictureCaptions[$0.id]?.contains(point) == true }?.id
    }
}

extension SceneBuilder {
    func caption(_ picture: Picture, frame: CGRect, layer: Int) {
        guard !picture.caption.isEmpty else { return }
        var cell = CGRect(
            x: frame.midX - max(60, frame.width / 2), y: frame.maxY + 5, width: max(120, frame.width), height: 32)
        if let owner = picture.owner, let body = regions[owner], cell.intersects(body.insetBy(dx: -6, dy: -6)) {
            cell.origin.y = frame.minY - cell.height - 5
        }
        var style = IdeaStyle()
        style.fontSize = 14
        var colors = [Graphic]()
        let path = text.box(picture.caption, style: style, rect: cell) { colors.append($0.graphic) }
        guard !path.isEmpty || !colors.isEmpty else { return }
        let ink = colors.reduce(path.boundingBoxOfPath) { $0.union($1.bounds) }
        let bounds = ink.insetBy(dx: -7, dy: -4)
        let field = CGPath(roundedRect: bounds, cornerWidth: 6, cornerHeight: 6, transform: nil)
        add(.shape(field, .mapColor("#FFFFFF", alpha: 0.92)), at: layer + 1)
        if !path.isEmpty { add(.shape(path, .mapColor("#20314A")), at: layer + 2) }
        for color in colors { add(color, at: layer + 2) }
        pictureCaptions[picture.id] = bounds
        measure.include(bounds, id: picture.id)
    }
}
