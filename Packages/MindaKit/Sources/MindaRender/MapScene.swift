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
    let previewBounds: CGRect
    package let upperItem: String?
    package let lowerItem: String?
    public let regions: [IdeaID: CGRect]
    public let labelBounds: [IdeaID: CGRect]
    public let pictureBounds: [String: CGRect]
    public let badgeBounds: [IdeaID: [CGRect]]
    public let unresolvedMarkers: Set<String>
    public let unresolvedImages: Set<String>
    private let layers: [Layer]
    private let pixelPreview: Bool

    fileprivate struct Layer {
        let order: Int
        let geometry: Graphic
        let bounds: CGRect
        let shadow: Bool
    }

    public init(_ file: MapFile) throws {
        try self.init(file, resolution: nil)
    }

    init(_ file: MapFile, resolution: CGFloat?) throws {
        pixelPreview = resolution != nil && file.map.metadata["model"] != nil
        layout = try BranchLayout(file.map, resolution: resolution)
        paper = .mapColor(file.map.theme.paper)
        let drawing = SceneBuilder(file: file, layout: layout, resolution: resolution)
        try drawing.build()
        regions = drawing.regions
        labelBounds = drawing.labelBounds
        pictureBounds = drawing.pictureBounds
        badgeBounds = drawing.badgeBounds
        layers = drawing.layers.sorted { $0.order < $1.order }
        bounds = drawing.bounds.isNull ? CGRect(x: -50, y: -20, width: 100, height: 40) : drawing.bounds
        upperItem = drawing.measure.upper
        lowerItem = drawing.measure.lower
        previewBounds = drawing.measure.bounds.isNull ? bounds : drawing.measure.bounds
        unresolvedMarkers = drawing.unknown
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
        context.interpolationQuality = pixelPreview ? .low : .high
        let clip = context.boundingBoxOfClipPath.insetBy(dx: -1, dy: -1)
        for layer in layers where layer.bounds.intersects(clip) {
            if layer.shadow {
                context.saveGState()
                context.setShadow(
                    offset: CGSize(width: 3 * camera.scale, height: -4 * camera.scale),
                    blur: camera.scale * 2, color: CGColor(gray: 0, alpha: 0.22))
            }
            if pixelPreview, case .picture(let source, let rect, let angle) = layer.geometry,
                let sample = PictureSampler(source, in: camera.view(rect), angle: angle),
                let surface = sample.image
            {
                let origin = camera.world(sample.area.origin)
                let size = CGSize(
                    width: sample.area.width / camera.scale, height: sample.area.height / camera.scale)
                Graphic.picture(surface, CGRect(origin: origin, size: size), 0).draw(in: context)
            } else {
                layer.geometry.draw(in: context)
            }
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
    var badgeBounds: [IdeaID: [CGRect]] = [:]
    var layers: [MapScene.Layer] = []
    var bounds = CGRect.null
    var images: [String: CGImage] = [:]
    var missing = Set<String>()
    var unknown = Set<String>()
    var markers = [MapMarker: MarkerDrawing]()

    let resolution: CGFloat?
    var measure: PreviewMeasure

    init(file: MapFile, layout: BranchLayout, resolution: CGFloat?) {
        self.resolution = resolution
        measure = PreviewMeasure(model: file.map.metadata["model"], scale: resolution ?? 1)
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
        if let data = file.resources[key],
            let graphic = MapImage.decode(data, legacy: file.map.metadata["model"] != nil)
        {
            images[key] = graphic
            return graphic
        }
        missing.insert(key)
        return nil
    }

    func build() throws {
        let map = file.map
        let imported = map.metadata["model"] != nil
        func sample(_ rect: CGRect) -> CGRect {
            if let resolution, imported { return MapPreview.sampleRect(rect, scale: resolution) }
            return rect
        }
        func layer(_ value: Int) -> Int { min(1_000_000, max(-1_000_000, value)) * 16 }
        for id in layout.index.visible {
            try Task.checkCancellation()
            guard let slot = layout.index.positions[id] else { continue }
            let idea = map.ideas[slot]
            var style = idea.style
            if let resolution, file.map.metadata["model"] != nil {
                style.fontSize = max(1, floor(style.fontSize * resolution)) / resolution
            }
            let title: String
            switch style.variant {
            case "upper_case": title = idea.title.uppercased()
            case "lower_case": title = idea.title.lowercased()
            default: title = idea.title
            }
            let branch = layout.branches[id].map { raw in
                if let resolution { return raw.atScale(resolution) }
                return raw
            }
            if let branch {
                let ink = CGColor.mapColor(style.ink)
                if imported && map.theme.shadows {
                    let shade = BranchShade(branch, resolution: resolution ?? 1)
                    add(.shape(shade.path, .mapColor("#C0C0C0")), at: -2)
                }
                if branch.start == branch.end {
                    add(.line(.path(branch.curve.points), ink, branch.start, false), at: 0, shadow: !imported)
                } else {
                    let silhouette = branch.curve.outline(start: branch.start, end: branch.end)
                    add(.shape(.path(silhouette, close: true), ink), at: 0, shadow: !imported)
                    for (location, diameter) in [
                        (branch.curve.at(0), branch.start), (branch.curve.at(1), branch.end),
                    ] {
                        let cap = CGRect(
                            center: location.position, size: CGSize(width: diameter, height: diameter))
                        add(.shape(CGPath(ellipseIn: cap, transform: nil), ink), at: 0)
                    }
                }
            }
            let root = idea.parent == nil
            let z = imported ? layer(style.layer) + 3 : (root ? 25 : 10)
            let label: CGPath
            var colored = [String: CGPath]()
            let icons = map.theme.showIcons ? idea.icons : []
            var frame = CGRect(center: idea.position, size: idea.size)
            if idea.kind == .branch, let branch {
                let classic = measure.classic
                let stride: CGFloat = classic ? 28 : 36
                let gap = CGFloat(icons.count) * stride
                let margin: CGFloat = classic ? ceil(idea.style.fontSize * 4 / 3) : 15
                let suffix = title.isEmpty ? "" : idea.attributes["labelSuffix"] ?? ""
                let run = text.branch(
                    title + suffix, style: style, path: branch, iconSpace: gap, resolution: resolution,
                    margin: margin)
                label = run.path
                measure.edge(branch, id: idea.incomingID ?? id, label: run, markers: !icons.isEmpty)
                frame = CGRect(center: idea.position, size: CGSize(width: 10, height: 10))
                for (i, key) in icons.enumerated() {
                    let scale = resolution ?? 1
                    let side = max(1, floor((classic ? 24 : 32) * scale)) / scale
                    let inset = (classic ? 30 : 20) + CGFloat(i) * stride
                    let fraction = min(1, inset / max(1, run.baseline.length))
                    let anchor = run.baseline.at(branch.reversed ? fraction : 1 - fraction)
                    let baseInset: CGFloat = !imported || classic ? 0 : 4
                    let badge = CGRect(
                        center: anchor.offset(max(0, side / 2 - baseInset)),
                        size: CGSize(width: side, height: side))
                    badgeBounds[id, default: []].append(badge)
                    icon(key, in: badge, at: z + 2)
                    frame = frame.union(badge)
                }
            } else {
                let box = BoxGeometry(idea)
                if let branch { measure.edge(branch, id: idea.incomingID ?? id, label: nil, markers: false) }
                measure.body(idea, box: box)
                let border = idea.attributes["boxBorder"] ?? style.ink
                if let key = idea.imageKey, let asset = image(key) {
                    let fit =
                        map.metadata["model"] == nil
                        ? MapImage.fit(CGSize(width: asset.width, height: asset.height), in: frame) : frame
                    add(.picture(asset, sample(fit), 0), at: z)
                } else if idea.kind != .floating {
                    let shape = BoxDrawing.path(for: idea, box: box)
                    if style.shape == "boxBracket" || style.shape == "boxCurlyBracket" {
                        add(.shape(CGPath(rect: frame, transform: nil), .mapColor(style.fill)), at: z)
                        add(.line(shape, .mapColor(border), style.strokeWidth, false), at: z)
                    } else {
                        add(
                            .shape(shape, .mapColor(style.fill), .mapColor(border), style.strokeWidth), at: z,
                            shadow: true)
                    }
                }
                let indent = CGFloat(icons.count) * 28
                for (i, key) in icons.enumerated() {
                    icon(
                        key,
                        in: CGRect(x: frame.minX + 5 + CGFloat(i) * 28, y: frame.midY - 12, width: 24, height: 24),
                        at: z + 2)
                }
                var area = box.labelArea(for: idea, legacy: imported)
                area.origin.x += indent
                area.size.width = max(0, area.width - indent)
                if let runs = idea.styledTitle {
                    colored = text.styledBox(runs, style: style, rect: area, resolution: resolution)
                    let footprint = CGMutablePath()
                    for key in colored.keys.sorted() {
                        guard let run = colored[key] else { continue }
                        footprint.addPath(run)
                        add(.shape(run, .mapColor(key)), at: z + 1)
                    }
                    label = footprint
                } else {
                    label = text.box(title, style: style, rect: area)
                }
                frame = box.envelope
            }
            if !label.isEmpty {
                labelBounds[id] = label.boundingBoxOfPath
                frame = frame.union(label.boundingBoxOfPath)
                if colored.isEmpty { add(.shape(label, .mapColor(style.text)), at: z + 1) }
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
            let graphic = Graphic.picture(asset, sample(rect), picture.rotation * .pi / 180)
            add(
                graphic,
                at: imported ? layer(picture.layer) + 8 : (picture.layer < 0 ? -5 : 20 + min(10, picture.layer)))
            measure.picture(picture, in: rect)
            pictureBounds[picture.id] = graphic.bounds
        }
        for link in map.connections {
            guard regions[link.from] != nil, regions[link.to] != nil,
                let source = layout.index.positions[link.from],
                let target = layout.index.positions[link.to]
            else { continue }
            let a = map.ideas[source].position
            let b = map.ideas[target].position
            let center =
                layout.index.roots.first.flatMap { layout.index.positions[$0] }.map { map.ideas[$0].position }
                ?? .zero
            let route = RelationshipPath(link, from: a, to: b, center: center)
            let line = route.curve
            let ink = CGColor.mapColor(link.ink)
            measure.connection(line, guides: route.anchors, width: link.width, arrow: link.arrowhead != "none")
            add(.line(.path(line.points), ink, link.width, link.dashed), at: -1)
            if link.arrowhead != "none" {
                let size = max(9, link.width * 5)
                let end = line.at(1 - size / max(1, line.length))
                add(.shape(.path([b, end.offset(size / 2), end.offset(-size / 2)], close: true), ink), at: 1)
            }
        }
    }

    func icon(_ key: String, in rect: CGRect, at z: Int) {
        let symbol = MapMarker(key: key)
        if symbol == nil { unknown.insert(key) }
        let marker = symbol ?? .question
        if markers[marker] == nil { markers[marker] = MarkerDrawing(marker, writer: text) }
        if let artwork = markers[marker] { add(.marker(artwork, rect), at: z) }
    }
}
