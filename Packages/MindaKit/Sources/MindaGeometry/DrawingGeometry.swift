import CoreGraphics
import Foundation
import MindaCore

public enum Trace {
    /// Reduce a mouse trace to document-space bends. Bound cost independently
    /// of pointer polling frequency and input duration.
    public static func guides(in samples: [CGPoint], tolerance: CGFloat) -> [CGPoint] {
        guard samples.count > 2 else { return [] }
        let end = samples.count - 1
        let interval = max(1, (end + 4094) / 4095)
        let points = stride(from: 0, to: end, by: interval).map { samples[$0] } + [samples[end]]
        let n = points.count - 1
        var work = [(0, n)]
        var chosen = [Int]()
        while let (start, finish) = work.popLast(), chosen.count < 128 {
            guard start + 1 < finish else { continue }
            let from = points[start], to = points[finish]
            let vx = to.x - from.x, vy = to.y - from.y
            let scale = max(0.000001, vx * vx + vy * vy)
            var far = max(0.01, tolerance)
            var index = start
            for i in (start + 1)..<finish {
                let p = points[i]
                let fraction = min(1, max(0, ((p.x - from.x) * vx + (p.y - from.y) * vy) / scale))
                let distance = p.distance(to: from.interpolate(to: to, fraction: fraction))
                if distance > far { far = distance; index = i }
            }
            if index == start { continue }
            chosen.append(index)
            work.append((start, index))
            work.append((index, finish))
        }
        return chosen.sorted().map { points[$0] }
    }
}

extension BranchLayout {
    public func handles(for node: Idea) -> [CGPoint] {
        guard let curve = branches[node.id]?.curve, let a = curve.points.first, let b = curve.points.last else {
            return []
        }
        if node.guides.isEmpty { return [curve.at(0.5).position] }
        if node.attributes["relativeControls"] != "true" { return node.guides }
        return node.guides.map { Self.resolve($0, from: a, to: b) }
    }
}

public enum Enclosure {
    /// Monotone chain. Collinear runs contribute their endpoints only.
    public static func hull(_ points: [CGPoint]) -> [CGPoint] {
        let sorted = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        guard sorted.count > 2 else { return sorted }
        func chain(_ points: some Sequence<CGPoint>) -> [CGPoint] {
            var result = [CGPoint]()
            for p in points where p != result.last {
                while result.count >= 2 {
                    let a = result[result.count - 2], b = result[result.count - 1]
                    if (b.x - a.x) * (p.y - a.y) > (b.y - a.y) * (p.x - a.x) { break }
                    result.removeLast()
                }
                result.append(p)
            }
            return result
        }
        let lower = chain(sorted)
        guard lower.count > 1 else { return lower }
        return Array(lower.dropLast()) + chain(sorted.reversed()).dropLast()
    }
}
