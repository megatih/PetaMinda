import CoreGraphics
import MindaCore

/// Resolve explicit guides first. An unconstrained relative relationship bows
/// toward the outside of the map, so it rarely crosses a central illustration.
public struct RelationshipPath: Sendable {
    public let anchors: [CGPoint]
    public let curve: Curve

    private init(points: [CGPoint], smooth: Bool) {
        anchors = points
        curve = Curve(points: points, smooth: smooth)
    }

    public init(_ link: Connection, source: Idea, target: Idea, center: CGPoint) {
        let a = source.position, b = target.position
        guard let paint = link.appearance else {
            self.init(link, from: a, to: b, center: center)
            return
        }
        var points: [CGPoint]
        switch paint.route {
        case .curved:
            points = RelationshipPath(link, from: a, to: b, center: center).anchors
        case .straight:
            points = [a, b]
        case .orthogonal:
            let dx = abs(a.x - b.x), dy = abs(a.y - b.y)
            if dx < 0.01 || dy < 0.01 {
                points = [a, b]
            } else if dx >= dy {
                let x = (a.x + b.x) / 2
                points = [a, CGPoint(x: x, y: a.y), CGPoint(x: x, y: b.y), b]
            } else {
                let y = (a.y + b.y) / 2
                points = [a, CGPoint(x: a.x, y: y), CGPoint(x: b.x, y: y), b]
            }
        }
        let end = points.count - 1
        points[0] = Self.contact(source, towards: points[1])
        points[end] = Self.contact(target, towards: points[end - 1])
        self.init(points: points, smooth: paint.route == .curved)
    }

    private static func contact(_ node: Idea, towards point: CGPoint) -> CGPoint {
        let box = BoxGeometry(node).attachment
        let p = node.position
        guard box.width > 0, box.height > 0, point.distance(to: p) > 0.001 else { return p }
        let u = abs(point.x - p.x) * 2 / box.width, v = abs(point.y - p.y) * 2 / box.height
        let extent: CGFloat
        switch node.style.shape {
        case "ellipse", "boxEllipse", "flowOr", "flowConnector": extent = hypot(u, v)
        case "flowDecision": extent = u + v
        default: extent = max(u, v)
        }
        return p.interpolate(to: point, fraction: 1 / max(extent, 0.001))
    }

    public init(_ link: Connection, from start: CGPoint, to end: CGPoint, center: CGPoint) {
        let controls: [CGPoint]
        if !link.relative {
            controls = link.points
        } else if !link.points.isEmpty {
            controls = link.points.map { BranchLayout.resolve($0, from: start, to: end) }
        } else {
            let dx = end.x - start.x, dy = end.y - start.y
            let cross = dx * (center.y - start.y) - dy * (center.x - start.x)
            let bow = (cross > 0 ? -0.2 : 0.2) * hypot(dx, dy)
            let offsets = [
                CGPoint(x: 1.0 / 6, y: bow * 0.55), CGPoint(x: 0.5, y: bow), CGPoint(x: 5.0 / 6, y: bow * 0.55),
            ]
            controls = abs(bow) < 0.001 ? [] : offsets.map { BranchLayout.resolve($0, from: start, to: end) }
        }
        anchors = [start] + controls + [end]
        curve = Curve(points: anchors)
    }
}
