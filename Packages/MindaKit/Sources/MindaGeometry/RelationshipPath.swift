import CoreGraphics
import MindaCore

/// Resolve explicit guides first. An unconstrained relative relationship bows
/// toward the outside of the map, so it rarely crosses a central illustration.
public struct RelationshipPath: Sendable {
    public let anchors: [CGPoint]
    public let curve: Curve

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
