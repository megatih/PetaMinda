import Foundation
import MindaCore

private struct AngularSpan {
    let start: CGFloat
    let extent: CGFloat
    var angle: CGFloat { start + extent / 2 }
}

extension DiagramGraph {
    /// A web uses the number of terminal ideas to allocate angular room. A
    /// radial map instead lets an author assign sibling weights independently.
    private func angles(weighted: Bool) -> [IdeaID: AngularSpan] {
        var mass = [IdeaID: CGFloat]()
        var slices = [IdeaID: AngularSpan]()
        for id in order.reversed() {
            if weighted {
                mass[id] = idea(id).diagram.importance
            } else {
                mass[id] = max(1, (children[id] ?? []).reduce(0) { $0 + (mass[$1] ?? 1) })
            }
        }
        for id in order {
            let span = slices[id] ?? AngularSpan(start: -CGFloat.pi / 2, extent: 2 * .pi)
            slices[id] = span
            guard let next = children[id] else { continue }
            let total = next.reduce(CGFloat.zero) { $0 + (mass[$1] ?? 1) }
            var previous: CGFloat = 0
            for child in next {
                let value = mass[child] ?? 1
                slices[child] = AngularSpan(
                    start: span.start + span.extent * previous / total, extent: span.extent * value / total)
                previous += value
            }
        }
        return slices
    }

    mutating func arrangeWeb() {
        let spans = angles(weighted: false)
        var owners = [IdeaID: IdeaID]()
        var rings = [IdeaID: [Int: [IdeaID]]]()
        var radii = [IdeaID: CGFloat]()
        var maxDepth = [IdeaID: Int]()
        for id in order {
            let level = depth[id] ?? 0
            let root = tree.parents[id].flatMap { owners[$0] } ?? id
            owners[id] = root
            rings[root, default: [:]][level, default: []].append(id)
            maxDepth[root] = max(level, maxDepth[root] ?? 0)
            let number = min(100, idea(id).title.count)
            radii[id] = level == 0 ? 84 : map.diagrams.webFitText ? min(86, 52 + CGFloat(number) * 0.85) : 62
        }
        var nextX: CGFloat = 0
        for root in roots {
            var distance: CGFloat = 0
            var lastSize: CGFloat = 0
            var ringDistances = [CGFloat]()
            for level in 0...(maxDepth[root] ?? 0) {
                let ids = rings[root]?[level] ?? []
                let largest = ids.compactMap { radii[$0] }.max() ?? 60
                if level > 0 { distance += lastSize + largest + 52 }
                if ids.count > 1 {
                    // The chord between adjacent centers must clear the two
                    // circles. Use a common radius per level to protect both
                    // immediate neighbors and nonadjacent large bubbles.
                    for i in ids.indices {
                        let now = spans[ids[i]]!.angle
                        let next = spans[ids[(i + 1) % ids.count]]!.angle
                        let chord = abs(sin((next - now) / 2))
                        distance = max(distance, (largest + 13) / max(chord, 0.000001))
                    }
                }
                ringDistances.append(distance)
                lastSize = largest
            }
            let edge = distance + lastSize
            let origin = CGPoint(x: nextX + edge, y: 0)
            nextX += 2 * edge + 90
            for (level, keys) in rings[root] ?? [:] {
                for key in keys {
                    let radius = radii[key] ?? 62
                    let angle = spans[key]!.angle
                    let location = CGPoint(
                        x: origin.x + ringDistances[level] * cos(angle),
                        y: origin.y + ringDistances[level] * sin(angle)
                    )
                    .offset(by: idea(key).diagram.webOffset)
                    let frame = CGRect(center: location, size: CGSize(width: 2 * radius, height: 2 * radius))
                    let title = frame.insetBy(dx: radius * 0.22, dy: radius * 0.36)
                    nodes[key] = DiagramNode(key, .circle, frame, title: title, depth: level)
                }
            }
        }
        for id in order {
            guard let parent = tree.parents[id], let p = nodes[parent], let q = nodes[id] else { continue }
            links.append(DiagramLink(parent, id, [p.center, q.center], curved: map.diagrams.webCurves))
        }
    }

    mutating func arrangeRings() {
        let spans = angles(weighted: true)
        let step: CGFloat = 136
        let hub: CGFloat = 104
        var owners = [IdeaID: IdeaID]()
        var reach = [IdeaID: CGFloat]()
        for id in order {
            let root = tree.parents[id].flatMap { owners[$0] } ?? id
            owners[id] = root
            reach[root] = max(reach[root] ?? hub, hub + step * CGFloat(depth[id] ?? 0))
        }
        var x: CGFloat = 0
        var origins = [IdeaID: CGPoint]()
        for root in roots {
            let radius = reach[root] ?? hub
            let anchor = CGPoint(x: x + radius, y: 0)
            origins[root] = anchor
            let frame = CGRect(center: anchor, size: CGSize(width: 2 * hub, height: 2 * hub))
            nodes[root] = DiagramNode(root, .circle, frame, title: frame.insetBy(dx: 25, dy: 42), depth: 0)
            x += 2 * radius + 90
        }
        for id in order {
            guard let level = depth[id], level > 0, let root = owners[id], let anchor = origins[root],
                let span = spans[id]
            else { continue }
            let outer = hub + step * CGFloat(level)
            let sector = RingSector(
                origin: anchor, inner: outer - step, outer: outer, start: span.start, extent: span.extent)
            let frame = CGRect(center: anchor, size: CGSize(width: outer * 2, height: outer * 2))
            let height = max(0, min(64, 2 * sector.inner * tan(min(.pi / 4, span.extent / 2)) - 7))
            let title = CGRect(center: sector.center, size: CGSize(width: step - 18, height: height))
            nodes[id] = DiagramNode(id, .wedge, frame, title: title, sector: sector, depth: level)
        }
    }
}
