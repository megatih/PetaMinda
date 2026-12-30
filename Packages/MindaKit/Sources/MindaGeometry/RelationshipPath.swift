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
        case .horizontalElbow, .verticalElbow, .horizontalCurve, .verticalCurve:
            let horizontal = paint.route == .horizontalElbow || paint.route == .horizontalCurve
            let curved = paint.route == .horizontalCurve || paint.route == .verticalCurve
            self.init(source: source, target: target, horizontal: horizontal, curved: curved)
            return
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

    /// Construct once in the requested direction. Turning the axes around
    /// preserves the same clearance and symmetry for top-to-bottom travel.
    private init(source: Idea, target: Idea, horizontal: Bool, curved: Bool) {
        let a = source.position, b = target.position
        guard a.distance(to: b) > 0.001 else {
            self.init(points: [a, b], smooth: false)
            return
        }
        func along(_ p: CGPoint) -> CGFloat { horizontal ? p.x : p.y }
        func bend(_ n: CGFloat, at point: CGPoint) -> CGPoint {
            horizontal ? CGPoint(x: n, y: point.y) : CGPoint(x: point.x, y: n)
        }
        func half(_ item: Idea) -> CGFloat {
            let rect = BoxGeometry(item).attachment
            return (horizontal ? rect.width : rect.height) * 0.5
        }
        let left = along(a), right = along(b)
        let ha = half(source), hb = half(target)
        let clearance = abs(right - left) - ha - hb
        let pivot: CGFloat
        if clearance < 16 {
            // Both endpoints face out when a turn cannot fit in the gap.
            pivot = max(left + ha, right + hb) + 36
        } else {
            let direction: CGFloat = right > left ? 1 : -1
            pivot = left + direction * (ha + clearance * 0.5)
        }
        let qa = bend(pivot, at: a), qb = bend(pivot, at: b)
        let head = Self.contact(source, towards: qa)
        let tail = Self.contact(target, towards: qb)
        guard curved else {
            self.init(points: [head, qa, qb, tail], smooth: false)
            return
        }
        var samples = [CGPoint]()
        let count = 48
        samples.reserveCapacity(count + 1)
        for step in 0...count {
            // Densify near the anchors to preserve the requested exit direction.
            let t = (1 - cos(.pi * CGFloat(step) / CGFloat(count))) * 0.5
            let l = head.interpolate(to: qa, fraction: t)
            let middle = qa.interpolate(to: qb, fraction: t)
            let r = qb.interpolate(to: tail, fraction: t)
            let p = l.interpolate(to: middle, fraction: t)
            samples.append(p.interpolate(to: middle.interpolate(to: r, fraction: t), fraction: t))
        }
        self.init(points: samples, smooth: false)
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
