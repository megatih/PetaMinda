import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// Immutable display list, shared by the interactive canvas and offscreen exports.
/// Spatial bounds refer to document coordinates, irrespective of backing scale.
public struct MapScene {
    public let layout: BranchLayout
    public let paper: CGColor
    public let bounds: CGRect
    public let regions: [IdeaID: CGRect]
    public let labelBounds: [IdeaID: CGRect]
    public let pictureBounds: [String: CGRect]
    public let unresolvedImages: Set<String>
    private let layers: [Layer]

    fileprivate struct Layer {
        let order: Int
        let geometry: Graphic
        let bounds: CGRect
        let shadow: Bool
    }

    public init(_ file: MapFile) throws {
        layout = try BranchLayout(file.map)
        paper = .mapColor(file.map.theme.paper)
        let drawing = SceneBuilder(file: file, layout: layout)
        try drawing.build()
        regions = drawing.regions
        labelBounds = drawing.labelBounds
        pictureBounds = drawing.pictureBounds
        layers = drawing.layers.sorted { $0.order < $1.order }
        bounds = drawing.bounds.isNull ? CGRect(x: -50, y: -20, width: 100, height: 40) : drawing.bounds
        unresolvedImages = drawing.missing
    }

    public func hit(_ point: CGPoint, tolerance: CGFloat = 7) -> IdeaID? {
        for id in layout.index.visible.reversed() {
            if regions[id]?.insetBy(dx: -tolerance, dy: -tolerance).contains(point) == true { return id }
        }
        for id in layout.index.visible.reversed() {
            guard let branch = layout.branches[id] else { continue }
            if branch.curve.distance(to: point) <= tolerance + branch.start * 0.4 { return id }
        }
        return nil
    }

    public func draw(in context: CGContext, camera: Camera = Camera()) {
        context.saveGState()
        context.translateBy(x: camera.offset.x, y: camera.offset.y)
        context.scaleBy(x: camera.scale, y: camera.scale)
        context.setLineJoin(.round)
        context.setLineCap(.round)
        context.interpolationQuality = .high
        let clip = context.boundingBoxOfClipPath.insetBy(dx: -1, dy: -1)
        for layer in layers where layer.bounds.intersects(clip) {
            if layer.shadow {
                context.saveGState()
                context.setShadow(
                    offset: CGSize(width: 3 * camera.scale, height: -4 * camera.scale),
                    blur: camera.scale * 2, color: CGColor(gray: 0, alpha: 0.22))
            }
            layer.geometry.draw(in: context)
            if layer.shadow { context.restoreGState() }
        }
        context.restoreGState()
    }
}

private final class SceneBuilder {
    let file: MapFile
    let layout: BranchLayout
    let text = TypeLayout()
    var regions: [IdeaID: CGRect] = [:]
    var labelBounds: [IdeaID: CGRect] = [:]
    var pictureBounds: [String: CGRect] = [:]
    var layers: [MapScene.Layer] = []
    var bounds = CGRect.null
    var images: [String: CGImage] = [:]
    var missing = Set<String>()

    init(file: MapFile, layout: BranchLayout) {
        self.file = file
        self.layout = layout
    }

    func add(_ graphic: Graphic, at order: Int, shadow: Bool = false) {
        let shade = shadow && file.map.theme.shadows
        var range = graphic.bounds
        guard !range.isNull else { return }
        if shade { range = range.union(range.offsetBy(dx: 4, dy: 5)) }
        bounds = bounds.union(range)
        layers.append(.init(order: order, geometry: graphic, bounds: range, shadow: shade))
    }

    func image(_ key: String) -> CGImage? {
        if let value = images[key] { return value }
        if let data = file.resources[key], let graphic = MapImage.decode(data) {
            images[key] = graphic
            return graphic
        }
        missing.insert(key)
        return nil
    }

    func build() throws {
        let map = file.map
        for id in layout.index.visible {
            try Task.checkCancellation()
            guard let slot = layout.index.positions[id] else { continue }
            let idea = map.ideas[slot]
            let style = idea.style
            let branch = layout.branches[id]
            if let branch {
                let silhouette = branch.curve.outline(start: branch.start, end: branch.end)
                add(.shape(.path(silhouette, close: true), .mapColor(style.ink)), at: 0, shadow: true)
            }
            let root = idea.parent == nil
            let z = root ? 25 : 10
            let label: CGPath
            let icons = map.theme.showIcons ? idea.icons : []
            var frame = CGRect(center: idea.position, size: idea.size)
            if idea.kind == .branch, let branch {
                let gap = CGFloat(icons.count) * 36
                label = text.branch(idea.title, style: style, path: branch, iconSpace: gap)
                frame = CGRect(center: idea.position, size: CGSize(width: 10, height: 10))
                for (i, key) in icons.enumerated() {
                    let fraction = 1 - (26 + CGFloat(i) * 36) / max(1, branch.curve.length)
                    let center = branch.curve.at(fraction).offset(
                        (branch.reversed ? -1 : 1) * (18 + branch.end / 2))
                    let badge = CGRect(center: center, size: CGSize(width: 27, height: 27))
                    icon(key, in: badge, at: z + 2)
                    frame = frame.union(badge)
                }
            } else {
                let border = idea.attributes["boxBorder"] ?? style.ink
                if let key = idea.imageKey, let asset = image(key) {
                    add(.picture(asset, frame, 0), at: z)
                } else if idea.kind != .floating {
                    let radius = style.rounded ? min(root ? 23 : 10, min(frame.width, frame.height) / 3) : 0
                    let shape =
                        style.shape == "boxEllipse"
                        ? CGPath(ellipseIn: frame, transform: nil)
                        : CGPath(roundedRect: frame, cornerWidth: radius, cornerHeight: radius, transform: nil)
                    add(
                        .shape(shape, .mapColor(style.fill), .mapColor(border), style.strokeWidth), at: z,
                        shadow: true)
                }
                let indent = CGFloat(icons.count) * 28
                for (i, key) in icons.enumerated() {
                    icon(
                        key,
                        in: CGRect(x: frame.minX + 5 + CGFloat(i) * 28, y: frame.midY - 12, width: 24, height: 24),
                        at: z + 2)
                }
                let area = CGRect(
                    x: frame.minX + indent, y: frame.minY, width: max(0, frame.width - indent),
                    height: frame.height)
                label = text.box(idea.title, style: style, rect: area)
            }
            if !label.isEmpty {
                labelBounds[id] = label.boundingBoxOfPath
                frame = frame.union(label.boundingBoxOfPath)
                add(.shape(label, .mapColor(style.text)), at: z + 1)
            }
            regions[id] = frame
            if idea.collapsed, layout.index.children[id] != nil {
                let marker = CGRect(x: idea.position.x + 4, y: idea.position.y - 7, width: 14, height: 14)
                icon("plus", in: marker, at: z + 3)
            }
        }

        for picture in map.pictures {
            if let owner = picture.owner, regions[owner] == nil { continue }
            guard let asset = image(picture.key) else { continue }
            let rect = layout.frame(for: picture, in: map)
            let graphic = Graphic.picture(asset, rect, picture.rotation * .pi / 180)
            add(graphic, at: picture.layer < 0 ? -5 : 20 + min(10, picture.layer))
            pictureBounds[picture.id] = graphic.bounds
        }
        for link in map.connections {
            guard regions[link.from] != nil, regions[link.to] != nil,
                let source = layout.index.positions[link.from],
                let target = layout.index.positions[link.to]
            else { continue }
            let a = map.ideas[source].position
            let b = map.ideas[target].position
            let controls =
                link.relative ? link.points.map { BranchLayout.resolve($0, from: a, to: b) } : link.points
            let line = Curve(points: [a] + controls + [b])
            let ink = CGColor.mapColor(link.ink)
            add(.line(.path(line.points), ink, link.width, link.dashed), at: -1)
            if link.arrowhead != "none" {
                let size = max(9, link.width * 5)
                let end = line.at(1 - size / max(1, line.length))
                add(.shape(.path([b, end.offset(size / 2), end.offset(-size / 2)], close: true), ink), at: 1)
            }
        }
    }

    func icon(_ key: String, in rect: CGRect, at z: Int) {
        let name = key.split(separator: ".").last.map(String.init)?.lowercased() ?? ""
        let number = name.filter(\.isNumber)
        let glyph: String
        let ink: String
        if name.contains("tick") || name.contains("check") {
            (glyph, ink) = ("✓", "#17995E")
        } else if name.contains("cross") {
            (glyph, ink) = ("×", "#D43742")
        } else if !number.isEmpty {
            (glyph, ink) = (String(number.prefix(3)), "#2389D1")
        } else {
            (glyph, ink) = (
                ["plus": "+", "star": "★", "heart": "♥", "flag": "⚑"][name] ?? String(name.prefix(1)).uppercased(),
                "#337EB5"
            )
        }
        add(.shape(CGPath(ellipseIn: rect, transform: nil), .mapColor(ink)), at: z)
        var style = IdeaStyle()
        style.fontSize = rect.height * 0.68
        style.bold = true
        add(.shape(text.box(glyph, style: style, rect: rect), .mapColor("#FFFFFF")), at: z + 1)
    }
}
