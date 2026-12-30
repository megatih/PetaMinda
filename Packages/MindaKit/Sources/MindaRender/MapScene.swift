import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// The layout pass and the painter must see the same string and styles.
private struct IdeaLettering {
    let title: String
    let fragments: [LabelRun]?

    init(_ idea: Idea, style: IdeaStyle, rank: Int?) {
        func display(_ text: String) -> String {
            switch style.variant {
            case "upper_case": text.uppercased()
            case "lower_case": text.lowercased()
            default: text
            }
        }

        var value = display(idea.title)
        var parts = idea.styledTitle
        if var runs = parts, idea.attributes["caseOverride"] == "true" {
            for i in runs.indices { runs[i].text = display(runs[i].text) }
            parts = runs
        }
        if idea.kind == .branch {
            let suffix = value.isEmpty ? "" : idea.attributes["labelSuffix"] ?? ""
            let prefix = rank.map { String($0) + ". " } ?? ""
            if !prefix.isEmpty { parts?.insert(LabelRun(prefix, style: style), at: 0) }
            if !suffix.isEmpty { parts?.append(LabelRun(suffix, style: style)) }
            value = prefix + value + suffix
        }
        title = value
        fragments = parts
    }
}

/// Immutable display list, shared by the interactive canvas and offscreen exports.
/// Spatial bounds refer to document coordinates, irrespective of backing scale.
public struct MapScene {
    /// Slot indices in layout always refer to this projection.
    public let map: MindMap
    public let layout: BranchLayout
    public let paper: CGColor
    public let bounds: CGRect
    let previewBounds: CGRect
    package let upperItem: String?
    package let lowerItem: String?
    public let regions: [IdeaID: CGRect]
    public let boundaryPaths: [String: CGPath]
    public let relationships: [String: RelationshipPath]
    public let annotationLabels: [String: CGRect]
    let annotationOrder: [MapAnnotation]
    let annotationStrokes: [String: CGFloat]
    public let labelBounds: [IdeaID: CGRect]
    public let pictureBounds: [String: CGRect]
    let pictureOrder: [PictureTarget]
    let backdrop: BackdropLayer?
    public let pictureCaptions: [String: CGRect]
    public let details: [ContentIndicator]
    public let badgeBounds: [IdeaID: [CGRect]]
    public let unresolvedMarkers: Set<String>
    public let unresolvedImages: Set<String>
    let layers: [Layer]
    private let hitOrder: [IdeaID]
    private let pixelPreview: Bool

    struct Layer {
        let order: Int
        let geometry: Graphic
        let bounds: CGRect
        let shadow: Bool
        let owners: [IdeaID]
        let title: Bool
    }

    public init(_ file: MapFile) throws {
        try self.init(file, resolution: nil)
    }

    init(_ file: MapFile, resolution: CGFloat?) throws {
        map = file.map
        pixelPreview = resolution != nil && file.map.metadata["model"] != nil
        layout = try BranchLayout(file.map, resolution: resolution)
        paper = .mapColor(file.map.theme.paper)
        let drawing = SceneBuilder(file: file, layout: layout, resolution: resolution)
        try drawing.build()
        regions = drawing.regions
        hitOrder = layout.index.visible.reversed().sorted {
            (drawing.ideaLayers[$0] ?? 0) > (drawing.ideaLayers[$1] ?? 0)
        }
        labelBounds = drawing.labelBounds
        boundaryPaths = drawing.boundaryPaths
        relationships = drawing.relationships
        annotationLabels = drawing.annotationLabels
        annotationOrder = drawing.annotationOrder.sorted { $0.1 > $1.1 }.map(\.0)
        annotationStrokes = drawing.annotationStrokes
        pictureBounds = drawing.pictureBounds
        pictureOrder = drawing.pictureOrder.sorted { $0.layer < $1.layer }
        pictureCaptions = drawing.pictureCaptions
        if let style = file.map.backdrop, let image = drawing.image(style.key) {
            backdrop = BackdropLayer(image: image, style: style)
        } else {
            backdrop = nil
        }
        badgeBounds = drawing.badgeBounds
        details = drawing.details
        layers = drawing.layers.sorted { $0.order < $1.order }
        bounds = drawing.bounds.isNull ? CGRect(x: -50, y: -20, width: 100, height: 40) : drawing.bounds
        upperItem = drawing.measure.upper
        lowerItem = drawing.measure.lower
        previewBounds = drawing.measure.bounds.isNull ? bounds : drawing.measure.bounds
        unresolvedMarkers = drawing.unknown
        unresolvedImages = drawing.missing
    }

    public static func measuredLabels(_ map: MindMap) throws -> [IdeaID: CGSize] {
        let text = TypeLayout()
        var result = [IdeaID: CGSize]()
        let ranks = map.branchRanks(in: try map.index())
        for idea in map.ideas where idea.kind == .branch {
            try Task.checkCancellation()
            let lettering = IdeaLettering(idea, style: idea.style, rank: ranks[idea.id])
            result[idea.id] = text.measured(
                lettering.title, style: idea.style, fragments: lettering.fragments ?? [])
        }
        return result
    }

    public func hit(_ point: CGPoint, tolerance: CGFloat = 7) -> IdeaID? {
        // Prefer ink to the empty space between a neighboring curved title and
        // its tip. Ties still respect the existing layer order.
        var closest: IdeaID?
        var distance = CGFloat.greatestFiniteMagnitude
        for id in hitOrder {
            guard let rect = labelBounds[id], rect.contains(point) else { continue }
            let separation = rect.center.distance(to: point)
            if separation < distance { closest = id; distance = separation }
        }
        if let closest { return closest }
        for id in hitOrder {
            if regions[id]?.insetBy(dx: -tolerance, dy: -tolerance).contains(point) == true { return id }
        }
        for id in hitOrder {
            guard let branch = layout.branches[id] else { continue }
            if branch.curve.distance(to: point) <= tolerance + branch.start * 0.4 { return id }
        }
        return nil
    }

    public func draw(
        in context: CGContext, camera: Camera = Camera(), including selection: Set<IdeaID>? = nil,
        showBackdrop: Bool = true, omittingLabels: Set<IdeaID> = []
    ) {
        context.saveGState()
        context.translateBy(x: camera.offset.x, y: camera.offset.y)
        context.scaleBy(x: camera.scale, y: camera.scale)
        context.setLineJoin(.round)
        context.setLineCap(.round)
        context.interpolationQuality = pixelPreview ? .low : .high
        let clip = context.boundingBoxOfClipPath.insetBy(dx: -1, dy: -1)
        if showBackdrop { backdrop?.draw(context, area: bounds.insetBy(dx: -32, dy: -32)) }
        for layer in layers where layer.bounds.intersects(clip) {
            if let selection, layer.owners.isEmpty || !layer.owners.allSatisfy(selection.contains) { continue }
            if layer.title, let key = layer.owners.first, omittingLabels.contains(key) { continue }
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

final class SceneBuilder {
    var boundaryPaths = [String: CGPath]()
    var relationships = [String: RelationshipPath]()
    var annotationLabels = [String: CGRect]()
    var annotationOrder = [(MapAnnotation, Int)]()
    var annotationStrokes = [String: CGFloat]()
    let file: MapFile
    let layout: BranchLayout
    let text = TypeLayout()
    var ideaLayers = [IdeaID: Int]()
    var regions: [IdeaID: CGRect] = [:]
    var labelBounds: [IdeaID: CGRect] = [:]
    var pictureOrder = [PictureTarget]()
    var pictureCaptions = [String: CGRect]()
    var pictureBounds: [String: CGRect] = [:]
    var details = [ContentIndicator]()
    var badgeBounds: [IdeaID: [CGRect]] = [:]
    var layers: [MapScene.Layer] = []
    var owners = [IdeaID]()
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

    var shadowPreference: Bool {
        if owners.count == 1, let id = owners.first, let i = layout.index.positions[id],
            let flag = file.map.ideas[i].attributes["displayShadow"].flatMap(Bool.init)
        {
            return flag
        }
        return file.map.theme.shadows
    }

    func add(_ graphic: Graphic, at order: Int, shadow: Bool = false, title: Bool = false) {
        let shade = shadow && shadowPreference
        var range = graphic.bounds
        guard !range.isNull else { return }
        if shade { range = range.union(range.offsetBy(dx: 4, dy: 5)) }
        bounds = bounds.union(range)
        layers.append(
            .init(order: order, geometry: graphic, bounds: range, shadow: shade, owners: owners, title: title))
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
        var pending = [(slot: Int, layer: Int)]()
        func sample(_ rect: CGRect) -> CGRect {
            if let resolution, imported { return MapPreview.sampleRect(rect, scale: resolution) }
            return rect
        }
        func layer(_ value: Int) -> Int { min(1_000_000, max(-1_000_000, value)) * 16 }
        let ranks = map.branchRanks(in: layout.index)
        for id in layout.index.visible {
            try Task.checkCancellation()
            guard let slot = layout.index.positions[id] else { continue }
            let idea = map.ideas[slot]
            owners = [id]
            var style = idea.style
            if let resolution, file.map.metadata["model"] != nil {
                style.fontSize = max(1, floor(style.fontSize * resolution)) / resolution
            }
            let lettering = IdeaLettering(idea, style: style, rank: ranks[id])
            let title = lettering.title
            let fragments = lettering.fragments
            let branch = layout.branches[id].map { raw in
                if let resolution { return raw.atScale(resolution) }
                return raw
            }
            if let branch {
                let ink = CGColor.mapColor(style.ink)
                if imported && shadowPreference {
                    let shade = BranchShade(branch, resolution: resolution ?? 1)
                    add(.shape(shade.path, .mapColor("#C0C0C0")), at: -2)
                }
                if idea.branchFinish != .plain {
                    let painter = BranchPainting(
                        curve: branch.curve, start: branch.start, end: branch.end,
                        visibleStart: branch.visibleStart)
                    for (index, mark) in painter.paint(idea.branchFinish, ink: ink).enumerated() {
                        add(mark, at: 0, shadow: index == 0 && !imported)
                        measure.include(mark.bounds, id: idea.incomingID ?? id)
                    }
                } else if branch.start == branch.end {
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
            let z = imported ? layer(style.layer) + 3 : layer(style.layer) * 2 + (root ? 25 : 10)
            ideaLayers[id] = z
            let label: CGPath
            var colored = [String: CGPath]()
            let show = idea.attributes["displayIcons"].flatMap(Bool.init) ?? map.theme.showIcons
            let icons = show ? idea.icons : []
            var frame = CGRect(center: idea.position, size: idea.size)
            if idea.kind == .branch, let branch {
                let classic = measure.classic
                let iconSize = idea.iconSize ?? (classic ? CGFloat(24) : 32)
                let stride = iconSize + 4
                let gap = CGFloat(icons.count) * stride
                let margin: CGFloat = classic ? ceil(idea.style.fontSize * 4 / 3) : 15
                let run = text.branch(
                    title, style: style, path: branch, iconSpace: gap, resolution: resolution,
                    margin: margin, fragments: fragments ?? [])
                colored = run.colors
                if let delta = idea.labelOffset {
                    var transform = CGAffineTransform(translationX: delta.x, y: delta.y)
                    label = run.path.copy(using: &transform) ?? run.path
                    colored = colored.mapValues { $0.copy(using: &transform) ?? $0 }
                    if !label.isEmpty { measure.include(label.boundingBoxOfPath, id: id) }
                } else {
                    label = run.path
                }
                measure.edge(branch, id: idea.incomingID ?? id, label: run, markers: !icons.isEmpty)
                frame = CGRect(center: idea.position, size: CGSize(width: 10, height: 10))
                for (i, key) in icons.enumerated() {
                    let scale = resolution ?? 1
                    let side = max(1, floor(iconSize * scale)) / scale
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
                    if idea.iconSize != nil || !imported { measure.include(badge, id: id) }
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
                } else if idea.kind == .floating {
                    if idea.effectiveFill > 0 {
                        add(
                            .shape(
                                CGPath(rect: frame, transform: nil),
                                .mapColor(style.fill, alpha: idea.effectiveFill)), at: z)
                    }
                } else {
                    let fill = CGColor.mapColor(style.fill, alpha: idea.effectiveFill)
                    let shape = BoxDrawing.path(for: idea, box: box)
                    if let symbol = idea.flowSymbol {
                        let artwork = FlowDrawing(symbol, in: box.content)
                        add(
                            .shape(artwork.border, fill, .mapColor(border), style.strokeWidth),
                            at: z, shadow: true)
                        if !artwork.detail.isEmpty {
                            add(.line(artwork.detail, .mapColor(border), style.strokeWidth, false), at: z)
                        }
                    } else if style.shape == "boxBracket" || style.shape == "boxCurlyBracket" {
                        add(.shape(CGPath(rect: frame, transform: nil), fill), at: z)
                        add(.line(shape, .mapColor(border), style.strokeWidth, false), at: z)
                    } else {
                        add(
                            .shape(shape, fill, .mapColor(border), style.strokeWidth), at: z,
                            shadow: true)
                    }
                }
                let iconSide = idea.iconSize ?? 24
                let indent = CGFloat(icons.count) * (iconSide + 4)
                for (i, key) in icons.enumerated() {
                    let rect = CGRect(
                        x: frame.minX + 5 + CGFloat(i) * (iconSide + 4), y: frame.midY - iconSide / 2,
                        width: iconSide, height: iconSide)
                    icon(key, in: rect, at: z + 2)
                    badgeBounds[id, default: []].append(rect)
                    if idea.iconSize != nil || !imported { measure.include(rect, id: id) }
                }
                var area = box.labelArea(for: idea, legacy: imported)
                area.origin.x += indent
                area.size.width = max(0, area.width - indent)
                if let runs = fragments {
                    colored = text.styledBox(runs, style: style, rect: area, resolution: resolution)
                    let footprint = CGMutablePath()
                    for key in colored.keys.sorted() {
                        guard let run = colored[key] else { continue }
                        footprint.addPath(run)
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
                if colored.isEmpty {
                    add(.shape(label, .mapColor(style.text)), at: z + 1, title: true)
                } else {
                    for key in colored.keys.sorted() {
                        guard let path = colored[key] else { continue }
                        add(.shape(path, .mapColor(key)), at: z + 1, title: true)
                    }
                }
            }
            regions[id] = frame
            if map.hiddenDetails.count < DetailKind.allCases.count, idea.content.hasDetails || idea.task != nil {
                pending.append((slot, z + 5))
            }
            if idea.collapsed, layout.index.children[id] != nil {
                let marker = CGRect(x: idea.position.x + 4, y: idea.position.y - 7, width: 14, height: 14)
                icon("plus", in: marker, at: z + 3)
            }
        }

        for picture in map.pictures {
            owners = [picture.owner].compactMap { $0 }
            if let owner = picture.owner, regions[owner] == nil { continue }
            guard let asset = image(picture.key) else { continue }
            let rect = layout.frame(for: picture, in: map)
            let angle = layout.angle(for: picture, in: map)
            let graphic = Graphic.picture(asset, sample(rect), angle)
            let order =
                imported ? layer(picture.layer) + 8 : (picture.layer < 0 ? -5 : 20 + min(10, picture.layer))
            add(graphic, at: order)
            var measured = picture
            if picture.followsBranch == true { measured.rotation = angle * 180 / .pi }
            measure.picture(measured, in: rect)
            pictureOrder.append(PictureTarget(id: picture.id, frame: rect, angle: angle, layer: order))
            caption(picture, frame: graphic.bounds, layer: order)
            pictureBounds[picture.id] = graphic.bounds
        }
        try drawAnnotations()
        if !pending.isEmpty {
            var positions = DetailPlacement()
            for rect in regions.values { positions.reserve(rect) }
            for rect in pictureBounds.values { positions.reserve(rect) }
            for rect in pictureCaptions.values { positions.reserve(rect) }
            for rect in annotationLabels.values { positions.reserve(rect) }
            for (slot, order) in pending {
                try Task.checkCancellation()
                let idea = map.ideas[slot]
                owners = [idea.id]
                if let frame = regions[idea.id] {
                    showContent(for: idea, in: frame, at: order, positions: &positions)
                }
            }
        }
    }

    func icon(_ key: String, in rect: CGRect, at z: Int) {
        if let resource = Idea.customIconKey(key), let art = image(resource) {
            let box = MapImage.fit(CGSize(width: art.width, height: art.height), in: rect)
            add(.picture(art, box, 0), at: z)
            return
        }
        if key.hasPrefix("emoji:") {
            if images[key] == nil { images[key] = MapImage.emoji(String(key.dropFirst(6))) }
            if let emoji = images[key] { add(.picture(emoji, rect, 0), at: z); return }
        }
        let symbol = MapMarker(key: key)
        if symbol == nil { unknown.insert(key) }
        let marker = symbol ?? .question
        if markers[marker] == nil { markers[marker] = MarkerDrawing(marker, writer: text) }
        if let artwork = markers[marker] { add(.marker(artwork, rect), at: z) }
    }
}
