import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

extension MapScene {
    /// A translucent boundary is picked on its stroke. Its members stay directly editable.
    public func hitAnnotation(at point: CGPoint, tolerance: CGFloat = 6) -> MapAnnotation? {
        for object in annotationOrder {
            if annotationLabels[object.id]?.contains(point) == true { return object }
            let radius = max(0.1, tolerance + (annotationStrokes[object.id] ?? 1) / 2)
            switch object {
            case .connection(let id):
                if let line = relationships[id]?.curve, line.distance(to: point) <= radius { return object }
            case .boundary(let id):
                guard let path = boundaryPaths[id],
                    path.boundingBoxOfPath.insetBy(dx: -radius, dy: -radius).contains(point)
                else { continue }
                if path.copy(strokingWithWidth: 2 * radius, lineCap: .round, lineJoin: .round, miterLimit: 1)
                    .contains(point)
                {
                    return object
                }
            }
        }
        return nil
    }

    public func frame(for annotation: MapAnnotation) -> CGRect {
        let path: CGRect? =
            switch annotation {
            case .boundary(let id): boundaryPaths[id]?.boundingBoxOfPath
            case .connection(let id): relationships[id].map { CGPath.path($0.curve.points).boundingBoxOfPath }
            }
        return (path ?? .null).union(annotationLabels[annotation.id] ?? .null)
    }
}

extension SceneBuilder {
    func drawAnnotations() throws {
        let map = file.map
        let center =
            layout.index.roots.first.flatMap { layout.index.positions[$0] }.map { map.ideas[$0].position } ?? .zero
        for link in map.connections {
            owners = [link.from, link.to]
            try Task.checkCancellation()
            guard regions[link.from] != nil, regions[link.to] != nil,
                let source = layout.index.positions[link.from], let target = layout.index.positions[link.to]
            else { continue }
            let route = RelationshipPath(
                link, source: map.ideas[source], target: map.ideas[target], center: center)
            relationships[link.id] = route
            let line = route.curve
            let paint = link.paint
            let ink = CGColor.mapColor(link.ink, alpha: paint.opacity)
            let layer = link.appearance == nil ? -1 : min(1_000_000, max(-1_000_000, link.layer)) * 16 + 1
            annotationOrder.append((.connection(link.id), layer))
            annotationStrokes[link.id] = link.width
            measure.connection(line, guides: route.anchors, width: link.width, arrow: link.arrowhead != "none")
            add(.patterned(.path(line.points), ink, link.width, paint.pattern), at: layer)
            let head = LinkMarker(rawValue: link.arrowhead) ?? .classic
            let arrowLayer = link.appearance == nil ? 1 : layer + 1
            for start in [false, true] {
                let marker = start ? paint.start : head
                let size = start ? paint.startSize : paint.endSize
                if marker == .none || line.length < 0.01 { continue }
                let tip = start ? route.anchors.first : route.anchors.last
                let inset = size / max(1, line.length)
                let base = line.at(start ? inset : 1 - inset)
                if let tip,
                    let symbol = markerGraphic(
                        marker, tip: tip, base: base, size: size, ink: ink, width: link.width)
                {
                    add(symbol, at: arrowLayer)
                    if link.appearance != nil { measure.include(symbol.bounds, id: link.id) }
                }
            }
            drawCaption(
                link.title, id: link.id, style: paint.labelStyle, at: line.at(0.5).position,
                ink: ink, layer: max(layer + 2, 35))
        }
        if !map.boundaries.isEmpty { try drawBoundaries() }
    }

    private func markerGraphic(
        _ marker: LinkMarker, tip: CGPoint, base: CurveSample, size: CGFloat, ink: CGColor, width: CGFloat
    ) -> Graphic? {
        let a = base.offset(size / 2)
        let b = base.offset(-size / 2)
        switch marker {
        case .none: return nil
        case .classic: return .shape(.path([tip, a, b], close: true), ink)
        case .open: return .line(.path([a, tip, b]), ink, width, false)
        case .circle:
            let box = CGRect(
                center: tip.interpolate(to: base.position, fraction: 0.5), size: CGSize(width: size, height: size))
            return .shape(CGPath(ellipseIn: box, transform: nil), ink)
        case .diamond:
            let opposite = tip.interpolate(to: base.position, fraction: 1.6)
            return .shape(.path([tip, a, opposite, b], close: true), ink)
        case .bar:
            let top = CGPoint(x: tip.x + a.x - base.position.x, y: tip.y + a.y - base.position.y)
            let bottom = CGPoint(x: tip.x + b.x - base.position.x, y: tip.y + b.y - base.position.y)
            return .line(.path([top, bottom]), ink, width, false)
        }
    }

    private func drawBoundaries() throws {
        let map = file.map
        var extents = regions
        for image in map.pictures {
            guard let owner = image.owner, let rect = pictureBounds[image.id] else { continue }
            extents[owner] = (extents[owner] ?? .null).union(rect)
        }
        var remaining = 2_000_000
        for group in map.boundaries {
            owners = group.members
            try Task.checkCancellation()
            let members = Set(group.members)
            let included = group.includesDescendants ? layout.index.descendants(of: members) : members
            remaining -= included.count
            guard remaining >= 0 else { throw MapError.limitExceeded }
            var rectangles = [CGRect]()
            for id in included {
                guard var frame = extents[id] else { continue }
                if let parent = layout.index.parents[id], included.contains(parent),
                    let branch = layout.branches[id]
                {
                    frame = frame.union(CGPath.path(branch.curve.points).boundingBoxOfPath)
                }
                rectangles.append(frame.insetBy(dx: -group.padding, dy: -group.padding))
            }
            let bounds = rectangles.reduce(CGRect.null) { $0.union($1) }
            guard !bounds.isNull else { continue }
            let shape = BoundaryDrawing.path(group.shape, boxes: rectangles, frame: bounds, padding: group.padding)
            let layer = min(1_000_000, max(-1_000_000, group.layer)) * 16 - 6
            annotationOrder.append((.boundary(group.id), layer))
            annotationStrokes[group.id] = group.width
            boundaryPaths[group.id] = shape
            let color = CGColor.mapColor(group.ink)
            add(.shape(shape, .mapColor(group.fill, alpha: group.fillOpacity)), at: layer)
            if group.width > 0 {
                add(.patterned(shape, color, group.width, group.pattern), at: layer + 1)
            }
            let box = shape.boundingBoxOfPath
            measure.include(box.insetBy(dx: -group.width, dy: -group.width), id: group.id)
            drawCaption(
                group.title, id: group.id, style: group.labelStyle, at: CGPoint(x: box.midX, y: box.minY),
                ink: color, layer: layer + 2)
        }
    }

    private func drawCaption(
        _ string: String, id: String, style: IdeaStyle, at center: CGPoint, ink: CGColor, layer: Int
    ) {
        guard !string.isEmpty else { return }
        let width = min(540, max(46, CGFloat(string.count + 2) * style.fontSize))
        let height = min(200, max(28, style.fontSize * 2.5))
        let area = CGRect(center: center, size: CGSize(width: width, height: height))
        var colors = [Graphic]()
        let label = text.box(string, style: style, rect: area) { colors.append($0.graphic) }
        guard !label.isEmpty || !colors.isEmpty else { return }
        let extent = colors.reduce(label.boundingBoxOfPath) { $0.union($1.bounds) }
        let box = extent.insetBy(dx: -9, dy: -6)
        annotationLabels[id] = box
        let tag = CGPath(roundedRect: box, cornerWidth: 8, cornerHeight: 8, transform: nil)
        add(.shape(tag, .mapColor(style.fill), ink, 1), at: layer)
        if !label.isEmpty { add(.shape(label, .mapColor(style.text)), at: layer + 1) }
        for color in colors { add(color, at: layer + 1) }
        measure.include(box, id: id)
    }
}

private enum BoundaryDrawing {
    static func path(_ shape: BoundaryShape, boxes: [CGRect], frame: CGRect, padding: CGFloat) -> CGPath {
        switch shape {
        case .rounded:
            let radius = min(28, frame.width / 4, frame.height / 4)
            return CGPath(roundedRect: frame, cornerWidth: radius, cornerHeight: radius, transform: nil)
        case .ellipse:
            let expanded = CGRect(
                center: frame.center, size: CGSize(width: frame.width * sqrt(2), height: frame.height * sqrt(2)))
            return CGPath(ellipseIn: expanded, transform: nil)
        case .cloud:
            var box = Idea(title: "", position: frame.center)
            box.size = frame.size
            box.style.shape = "boxCloud"
            return BoxDrawing.path(for: box, box: BoxGeometry(box))
        case .outline:
            let corners = boxes.flatMap { box in
                [
                    box.origin, CGPoint(x: box.maxX, y: box.minY), CGPoint(x: box.maxX, y: box.maxY),
                    CGPoint(x: box.minX, y: box.maxY),
                ]
            }
            let polygon = Enclosure.hull(corners)
            guard polygon.count >= 3 else { return CGPath(rect: frame, transform: nil) }
            let path = CGMutablePath()
            let radius = min(50, padding * 1.4)
            for (index, vertex) in polygon.enumerated() {
                let prior = polygon[(index + polygon.count - 1) % polygon.count]
                let next = polygon[(index + 1) % polygon.count]
                func near(_ point: CGPoint) -> CGPoint {
                    vertex.interpolate(to: point, fraction: min(0.45, radius / max(1, point.distance(to: vertex))))
                }
                if index == 0 { path.move(to: near(prior)) } else { path.addLine(to: near(prior)) }
                path.addQuadCurve(to: near(next), control: vertex)
            }
            path.closeSubpath()
            return path
        }
    }
}
