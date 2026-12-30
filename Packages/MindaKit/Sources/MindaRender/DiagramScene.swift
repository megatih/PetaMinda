import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// A single display list feeds the window, exports, and gallery images.
/// Paths and labels use unscaled document points in a flipped context.
public struct DiagramRoute {
    public let start: CGPoint
    public let end: CGPoint
    public let path: CGPath
}

public struct DiagramScene {
    public let relationships: [String: DiagramRoute]
    public let layout: DiagramLayout
    public let shapes: [IdeaID: CGPath]
    public let labels: [IdeaID: CGRect]
    public let pictures: [IdeaID: CGRect]
    public let disclosures: [IdeaID: CGRect]
    public let bounds: CGRect
    public let paper: CGColor
    public let stationery: DiagramPaper
    let backdrop: BackdropLayer?
    let layers: [Graphic]

    public init(_ file: MapFile, kind: DiagramKind, focus: IdeaID? = nil, includeAncestors: Bool = false) throws {
        let layout = try DiagramLayout(file.map, kind: kind, focus: focus, includeAncestors: includeAncestors)
        let drawing = DiagramPainter(file, layout)
        try drawing.build()
        self.layout = layout
        relationships = drawing.relationships
        shapes = drawing.shapes
        labels = drawing.labels
        pictures = drawing.pictures
        disclosures = drawing.disclosures
        layers = drawing.layers
        bounds = drawing.extra.union(layout.bounds)
        let preferences = file.map.diagrams
        stationery = kind == .brainstorm ? preferences.boardPaper : kind == .web ? preferences.webPaper : .white
        paper =
            switch stationery {
            case .grid, .dotted: CGColor.mapColor("#F4F7FA")
            case .linen: CGColor.mapColor("#FAF7F0")
            case .slate: CGColor.mapColor("#182A3D")
            case .white: CGColor.mapColor("#FFFFFF")
            }
        if let style = preferences.background(for: kind), let bytes = file.resources[style.key],
            let image = MapImage.decode(bytes)
        {
            backdrop = BackdropLayer(image: image, style: style)
        } else {
            backdrop = nil
        }
    }

    public func draw(in context: CGContext, camera: Camera, viewport: CGRect, transparent: Bool = false) {
        guard camera.scale > 0, !viewport.isEmpty else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: viewport)
        if !transparent { context.setFillColor(paper); context.fill(viewport) }
        if !transparent && (stationery == .grid || stationery == .dotted) {
            let spacing = max(14, min(100, camera.scale * 28))
            let x0 = camera.offset.x.truncatingRemainder(dividingBy: spacing) - spacing
            let y0 = camera.offset.y.truncatingRemainder(dividingBy: spacing) - spacing
            let verticals = stride(from: x0, through: viewport.maxX, by: spacing)
            let horizontals = stride(from: y0, through: viewport.maxY, by: spacing)
            if stationery == .dotted {
                context.setFillColor(.mapColor("#ADC0CF", alpha: 0.72))
                for y in horizontals {
                    context.fill(verticals.map { CGRect(x: $0 - 0.85, y: y - 0.85, width: 1.7, height: 1.7) })
                }
            } else {
                context.setStrokeColor(.mapColor("#CCDAE5", alpha: 0.85))
                context.setLineWidth(0.6)
                for x in verticals {
                    context.move(to: CGPoint(x: x, y: 0)); context.addLine(to: CGPoint(x: x, y: viewport.maxY))
                }
                for y in horizontals {
                    context.move(to: CGPoint(x: 0, y: y)); context.addLine(to: CGPoint(x: viewport.maxX, y: y))
                }
                context.strokePath()
            }
        }
        context.translateBy(x: camera.offset.x, y: camera.offset.y)
        context.scaleBy(x: camera.scale, y: camera.scale)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        if !transparent { backdrop?.draw(context, area: bounds.insetBy(dx: -40, dy: -40)) }
        let clip = context.boundingBoxOfClipPath.insetBy(dx: -4, dy: -4)
        for layer in layers where clip.intersects(layer.bounds) { layer.draw(in: context) }
    }

    public func png(size: CGSize = CGSize(width: 1240, height: 820)) throws -> Data {
        guard size.width >= 1, size.height >= 1, size.width <= 16384, size.height <= 16384,
            size.width * size.height <= 100_000_000, let space = CGColorSpace(name: CGColorSpace.sRGB),
            let cg = CGContext(
                data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        cg.translateBy(x: 0, y: size.height)
        cg.scaleBy(x: 1, y: -1)
        let fit = Camera.fitted(to: bounds, size: size, padding: 30, maximumScale: 32)
        draw(in: cg, camera: fit, viewport: CGRect(origin: .zero, size: size))
        guard let image = cg.makeImage() else { throw MapError.invalidFile }
        return try MapImage.encode(image)
    }
}

final class DiagramPainter {
    let file: MapFile
    let layout: DiagramLayout
    let paper: DiagramPaper
    let writer = TypeLayout()
    var relationships = [String: DiagramRoute]()
    var shapes = [IdeaID: CGPath]()
    var labels = [IdeaID: CGRect]()
    var pictures = [IdeaID: CGRect]()
    var disclosures = [IdeaID: CGRect]()
    var layers = [Graphic]()
    var extra = CGRect.null
    var accents = [IdeaID: String]()
    var assets = [String: CGImage]()
    var art = [IdeaID: String]()
    var isBoard: Bool { layout.kind == .brainstorm }
    var options: DiagramOptions { file.map.diagrams }

    init(_ file: MapFile, _ layout: DiagramLayout) {
        self.file = file
        self.layout = layout
        paper =
            layout.kind == .brainstorm
            ? file.map.diagrams.boardPaper : layout.kind == .web ? file.map.diagrams.webPaper : .white
        for picture in file.map.pictures {
            if let owner = picture.owner, art[owner] == nil { art[owner] = picture.key }
        }
    }

    func build() throws {
        let tree = layout.index
        for key in layout.order {
            let idea = file.map.ideas[tree.positions[key]!]
            let level = layout.nodes[key]!.depth
            let inherited = tree.parents[key].flatMap { accents[$0] }
            let own = ["none", "#FFFFFF", "#ffffff"].contains(idea.style.ink) ? "#287E95" : idea.style.ink
            accents[key] = level == 0 ? "#175665" : level > 1 && layout.kind == .radial ? inherited ?? own : own
        }
        let treeLinks = layout.links.filter { $0.connection == nil }
        let boardLinks = isBoard ? Dictionary(grouping: treeLinks, by: { $0.from }) : [:]
        if !isBoard { for link in treeLinks { edge(link) } }
        for key in layout.order {
            try Task.checkCancellation()
            guard let node = layout.nodes[key], let slot = tree.positions[key] else { continue }
            let idea = file.map.ideas[slot]
            let accent = accents[key] ?? "#127783"
            let body = silhouette(node)
            shapes[key] = body
            for link in boardLinks[key] ?? [] { edge(link) }
            paint(idea, node, body, accent)
            label(idea, node, accent)
            if tree.children[key] != nil { disclosure(idea, node, accent) }
        }
        for link in layout.links where link.connection != nil { edge(link) }
    }

    func edge(_ link: DiagramLink) {
        guard var start = link.points.first, var end = link.points.last else { return }
        if link.connection != nil, let from = layout.nodes[link.from], let to = layout.nodes[link.to] {
            func border(_ node: DiagramNode, toward: CGPoint) -> CGPoint {
                let center = node.anchor
                let delta = center.direction(to: toward)
                let area = node.shape == .group || node.shape == .list ? node.title : node.frame
                let reach =
                    node.shape == .circle
                    ? area.width / 2
                    : min(area.width / max(0.001, abs(delta.x)), area.height / max(0.001, abs(delta.y))) / 2
                return CGPoint(x: center.x + delta.x * reach, y: center.y + delta.y * reach)
            }
            start = border(from, toward: to.anchor)
            end = border(to, toward: from.anchor)
        }
        let ink =
            link.connection?.ink ?? (layout.kind == .web ? accents[link.to] : nil)
            ?? (paper == .slate ? "#ADBDCA" : "#93ABBC")
        let path = CGMutablePath()
        if link.curved {
            path.move(to: start)
            let mid = start.interpolate(to: end, fraction: 0.5)
            if isBoard && link.connection == nil {
                path.addCurve(
                    to: end, control1: CGPoint(x: start.x, y: mid.y), control2: CGPoint(x: end.x, y: mid.y))
            } else {
                let v = start.direction(to: end)
                let bow = min(74, start.distance(to: end) * 0.18)
                let control = CGPoint(x: mid.x - v.y * bow, y: mid.y + v.x * bow)
                path.addQuadCurve(to: end, control: control)
            }
        } else {
            path.addLines(between: link.points)
        }
        if let relation = link.connection {
            relationships[relation.id] = DiagramRoute(start: start, end: end, path: path)
            let width = min(8, max(1.5, relation.width))
            let drawing = Graphic.line(path, .mapColor(ink, alpha: 0.78), width, true)
            extra = extra.union(drawing.bounds)
            layers.append(drawing)
        } else {
            layers.append(.line(path, .mapColor(ink, alpha: 0.75), layout.kind == .web ? 3.8 : 2.4, false))
        }
    }

    func silhouette(_ node: DiagramNode) -> CGPath {
        if let ring = node.sector {
            let path = CGMutablePath()
            let end = ring.start + ring.extent
            path.move(to: ring.point(angle: ring.start, radius: ring.outer))
            path.addArc(
                center: ring.origin, radius: ring.outer, startAngle: ring.start, endAngle: end, clockwise: false)
            path.addLine(to: ring.point(angle: end, radius: ring.inner))
            path.addArc(
                center: ring.origin, radius: ring.inner, startAngle: end, endAngle: ring.start, clockwise: true)
            path.closeSubpath()
            return path
        }
        if node.shape == .packed || node.shape == .circle { return CGPath(ellipseIn: node.frame, transform: nil) }
        let corner: CGFloat = node.shape == .card && !options.business ? 5 : node.shape == .group ? 20 : 12
        return CGPath(roundedRect: node.frame, cornerWidth: corner, cornerHeight: corner, transform: nil)
    }
}
