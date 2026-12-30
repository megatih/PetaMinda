import CoreGraphics
import Foundation
import MindaCore

public struct Branch: Sendable {
    public let curve: Curve
    public let start: CGFloat
    public let end: CGFloat
    public let visibleStart: CGFloat
    public var reversed: Bool { curve.points[0].x > curve.points[curve.points.count - 1].x }
    public func width(at fraction: CGFloat) -> CGFloat { start + (end - start) * fraction }
}

public struct BranchLayout: Sendable {
    public let index: GraphIndex
    public let branches: [IdeaID: Branch]

    public init(_ map: MindMap) throws {
        let index = try map.index()
        self.index = index
        var paths: [IdeaID: Branch] = [:]
        let widths = map.theme.widths
        let middle = widths[min(1, widths.count - 1)]
        let last = widths[widths.count - 1]
        let legacy = map.metadata["model"] != nil
        for id in index.visible {
            guard let slot = index.positions[id], let parentID = map.ideas[slot].parent,
                let parentSlot = index.positions[parentID]
            else { continue }
            let tip = map.ideas[slot]
            let parent = map.ideas[parentSlot]
            let primary = parent.parent == nil
            var from = parent.position
            var to = tip.position
            let sign: CGFloat = to.x >= from.x ? 1 : -1
            if parent.kind == .box || parent.kind == .flow { from.x += sign * parent.size.width / 2 }
            if tip.kind == .box || tip.kind == .flow { to.x -= sign * tip.size.width / 2 }
            let profile = tip.attributes["organic"].flatMap(Int.init) ?? map.theme.organic
            let anchors: [CGPoint]
            if tip.guides.isEmpty {
                anchors = Self.anchors(from: from, to: to, primary: primary, profile: profile)
            } else {
                let relative = tip.attributes["relativeControls"] == "true"
                let handles = relative ? tip.guides.map { Self.resolve($0, from: from, to: to) } : tip.guides
                anchors = [from] + handles + [to]
            }
            let curve = Curve(points: anchors, smooth: profile != 4)
            let level = index.depth[id] ?? 1
            let continues = index.children[id] != nil || tip.kind == .box
            let baseWidth = legacy ? (primary ? widths[0] : middle) : widths[min(level - 1, widths.count - 1)]
            let tipWidth =
                legacy ? (continues ? middle : last) : (continues ? widths[min(level, widths.count - 1)] : last)
            var fraction: CGFloat = 0
            if primary, parent.size.width > 0, parent.size.height > 0 {
                let box = CGRect(center: parent.position, size: parent.size)
                var low: CGFloat = 0, high: CGFloat = 1
                for _ in 0..<14 {
                    let mid = (low + high) / 2
                    if box.contains(curve.at(mid).position) { low = mid } else { high = mid }
                }
                fraction = low
            }
            paths[id] = Branch(
                curve: curve, start: tip.style.startWidth ?? baseWidth,
                end: tip.style.endWidth ?? tipWidth, visibleStart: fraction)
        }
        branches = paths
    }

    public func frame(for picture: Picture, in map: MindMap) -> CGRect {
        guard let owner = picture.owner, let slot = index.positions[owner] else { return picture.frame }
        let idea = map.ideas[slot]
        let delta = CGSize(width: picture.offset.x, height: picture.offset.y)
        if picture.relative, let branch = branches[owner] {
            let sample = branch.curve.at(picture.frame.origin.x)
            let center = sample.offset(picture.frame.origin.y * (branch.reversed ? -1 : 1))
            return CGRect(center: center.offset(by: delta), size: picture.frame.size)
        }
        let origin = CGRect(center: idea.position, size: idea.size).origin
        return picture.frame.offsetBy(dx: origin.x + delta.width, dy: origin.y + delta.height)
    }

    /// An interchange guide uses distance along the chord and a signed normal displacement.
    public static func resolve(_ guide: CGPoint, from: CGPoint, to: CGPoint) -> CGPoint {
        let anchor = from.interpolate(to: to, fraction: guide.x)
        return CurveSample(position: anchor, tangent: from.direction(to: to)).offset(-guide.y)
    }

    public static func anchors(from p: CGPoint, to q: CGPoint, primary: Bool, profile: Int) -> [CGPoint] {
        let dx = q.x - p.x, dy = q.y - p.y
        let w = abs(dx), h = abs(dy)
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: p.x + dx * x, y: p.y + dy * y)
        }
        guard h > 0.01, w > 0.01, profile != 6 else { return [p, q] }
        if profile == 4 {
            let turn = min(primary ? 0.5 : 0.2, (primary ? 100 : 10) / w)
            return primary ? [p, at(turn, 1), q] : [p, at(turn, 0), at(turn, 1), q]
        }
        if profile == 5 {
            let straight = 1 - min(1, 30 / h)
            let reach = min(1, min(h, 30) / w)
            var result = [p]
            if straight > 0.001 { result += [at(0, straight / 2), at(0, straight)] }
            for step in 1...4 {
                let theta = CGFloat(step) * .pi / 8
                result.append(at((1 - cos(theta)) * reach, straight + sin(theta) * (1 - straight)))
            }
            if reach < 1 {
                for stride: CGFloat in [0.01, 1 / 3, 2 / 3] { result.append(at(reach + stride * (1 - reach), 1)) }
            }
            if primary {
                let drift = min(100, w) * (dx > 0 ? 1 : -1)
                for i in result.indices {
                    let proposed = result[i].x + drift * ((result[i].y - p.y) / dy)
                    result[i].x = dx > 0 ? min(q.x, proposed) : max(q.x, proposed)
                }
            }
            return result + [q]
        }
        if primary {
            let approach = (1 + min(2, h / w)) / 8
            let departure = h > w ? 1 - min(0.25, 0.1 + 5 / h) : 0.875
            return [p, at(0.25, approach), at(0.75, departure), q]
        }
        switch profile {
        case 1, 2:
            let middle = profile == 1 ? at(0.30035, 0.8) : at(0.28269, 0.82105)
            return [p, at(0.09894, 0.33684), middle, at(0.65724, 0.96842), q]
        case 3:
            let stretch = min(1, 100 / w)
            var curve = [p]
            for step in 1...3 {
                let t = CGFloat(step) / 4
                let skew = sin(.pi * t) / 7
                curve.append(at(t * (1 - skew) * stretch, t * (1 + skew)))
            }
            if stretch < 1 { curve.append(at((1 + stretch) / 2, 1)) }
            return curve + [q]
        default: return [p, at(0.2, 13 / 23), at(0.5, 0.9), q]
        }
    }
}
