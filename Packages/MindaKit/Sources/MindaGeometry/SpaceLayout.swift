import CoreGraphics
import Foundation
import MindaCore
import simd

public struct SpaceNode: Sendable {
    public let key: IdeaID
    public let slot: Int
    public let depth: Int
    public let center: SIMD3<Float>
    public let radius: Float
    public let model: SpatialObject?
    public let modelSize: Float
    public var objectCenter: SIMD3<Float> { center + SIMD3(0, modelSize * 0.6 + radius, 0) }
    public var bounds: SpaceBounds {
        if model == nil { return SpaceBounds(center, radius + 2) }
        return SpaceBounds(center + SIMD3(0, modelSize * 0.58, 0), modelSize * 0.87 + radius)
    }
}

public struct SpaceRail: Sendable {
    public let from: Int
    public let to: Int
    public let path: [SIMD3<Float>]
    public let start: Float
    public let end: Float
    public let ink: String
    public let isLink: Bool
}

public struct SpaceLayout: Sendable {
    public let nodes: [SpaceNode]
    public let rails: [SpaceRail]
    public let slots: [IdeaID: Int]
    public let tree: GraphIndex

    public init(_ map: MindMap) throws {
        let flat = try BranchLayout(map)
        tree = flat.index
        var values = [SpaceNode]()
        var keys = [IdeaID: Int]()
        var branches = [SpaceRail]()
        let count = tree.visible.count
        let samples = count > 4000 ? 3 : count > 600 ? 7 : 18
        for key in tree.visible {
            try Task.checkCancellation()
            guard let slot = tree.positions[key] else { throw MapError.missingIdea }
            let idea = map.ideas[slot]
            let depth = tree.depth[key] ?? 0
            let pose = idea.spatial
            let rise = -34 * log2(Float(depth) + 1)
            let center = SIMD3(Float(idea.position.x), rise, Float(idea.position.y)) + pose.offset
            let radius: Float = depth == 0 ? 30 : depth == 1 ? 15 : depth == 2 ? 9 : 6.5
            let model = map.space.showObjects ? pose.object : nil
            let node = SpaceNode(
                key: key, slot: slot, depth: depth, center: center, radius: radius,
                model: model, modelSize: (depth == 0 ? 126 : depth == 1 ? 90 : 74) * pose.scale)
            let target = values.count
            keys[key] = target
            values.append(node)
            guard let parent = idea.parent, let source = keys[parent], let branch = flat.branches[key] else {
                continue
            }
            let a = values[source], b = node
            let p0 = branch.curve.at(0).position, p1 = branch.curve.at(1).position
            let bulge = min(simd_distance(a.center, b.center) * 0.12, depth == 1 ? 38 : 17)
            let stepCount = branch.curve.points.count < 3 ? min(5, samples) : samples
            var path = [a.center]
            for n in 1..<stepCount {
                let t = Float(n) / Float(stepCount)
                let mix = CGFloat(t)
                let curve = branch.curve.at(mix).position
                let line = p0.interpolate(to: p1, fraction: mix)
                let offset = SIMD3(Float(curve.x - line.x), bulge * 4 * t * (1 - t), Float(curve.y - line.y))
                path.append(a.center + (b.center - a.center) * t + offset)
            }
            path.append(b.center)
            let width = max(1.6, min(18, Float(branch.start) * 0.65))
            let tip = max(1.3, min(12, Float(branch.end) * 0.5))
            branches.append(
                SpaceRail(
                    from: source, to: target, path: path, start: width, end: tip, ink: idea.style.ink,
                    isLink: false))
        }
        if map.space.showLinks {
            for edge in map.connections {
                guard let from = keys[edge.from], let to = keys[edge.to] else { continue }
                let a = values[from].center, b = values[to].center
                let peak = min(260, simd_distance(a, b) * 0.26 + 50)
                var path = [SIMD3<Float>]()
                for n in 0...samples {
                    let t = Float(n) / Float(samples)
                    path.append(a + (b - a) * t + SIMD3(0, peak * 4 * t * (1 - t), 0))
                }
                branches.append(
                    SpaceRail(from: from, to: to, path: path, start: 1.75, end: 1.45, ink: edge.ink, isLink: true))
            }
        }
        nodes = values
        rails = branches
        slots = keys
    }
    public func node(_ key: IdeaID) -> SpaceNode? { slots[key].map { nodes[$0] } }

    public func fitted(
        size: CGSize, from orbit: Orbit = Orbit(), on ids: Set<IdeaID>? = nil,
        padding: CGFloat = 54
    ) throws -> Perspective {
        var shapes = [SpaceBounds]()
        if let ids { shapes = ids.compactMap { node($0)?.bounds } }
        if shapes.isEmpty {
            shapes = nodes.map(\.bounds)
            for rail in rails {
                for point in rail.path.dropFirst().dropLast() { shapes.append(SpaceBounds(point, rail.start)) }
            }
        } else if shapes.count == 1, let first = shapes.first {
            shapes = [SpaceBounds(first.point, max(54, first.radius))]
        }
        let initial = try Perspective(orbit: orbit, size: size)
        return try Perspective(orbit: initial.fitted(to: shapes, padding: padding), size: size)
    }

    /// Depth has precedence over distance from the pointer for overlapping solids.
    public func hit(_ point: CGPoint, lens: Perspective, including ids: Set<IdeaID>? = nil) -> IdeaID? {
        var best: Float = .infinity
        var winner: IdeaID?
        func check(_ world: SIMD3<Float>, _ radius: Float, _ key: IdeaID) {
            guard let p = lens.project(world), p.depth - radius < best else { return }
            let inset = max(7, CGFloat(radius) * p.scale)
            let gap = p.point.distance(to: point)
            if gap <= inset {
                let distance = p.depth - radius * sqrt(max(0, 1 - Float(gap * gap / (inset * inset))))
                if distance < best { best = distance; winner = key }
            }
        }
        for node in nodes where ids?.contains(node.key) != false {
            check(node.center, node.radius, node.key)
            if node.model != nil { check(node.objectCenter, node.modelSize * 0.52, node.key) }
        }
        return winner
    }
}
