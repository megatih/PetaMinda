import CoreGraphics
import Foundation
import MindaCore

public struct Branch: Equatable, Sendable {
    public let curve: Curve
    public let start: CGFloat
    public let end: CGFloat
    public let visibleStart: CGFloat
    public let obstruction: CGRect?
    /// Native elbow styles place text on the final horizontal run. Imported
    /// paths keep their original baseline until the style is changed.
    let horizontalStart: CGPoint?
    public internal(set) var forkInset: CGFloat = 0

    /// At distance s from the fork, the space below the adjacent ray is
    /// s * sin(angle). Keep the cap height, padding and stroke inside it.
    mutating func reserveRoom(above: Branch, angle: CGFloat, font: CGFloat) {
        guard angle > 0, angle < CGFloat.pi / 2 else { return }
        let height = font + 8 + max(start, end) * 0.5
        let radius = max(above.start, above.end) * 0.5 + 1.5
        let needed = (height * cos(angle) + radius) / sin(angle)
        forkInset = min(needed, curve.length * 0.65)
    }
    /// A traced curve can share its first tangent with another curve for a long
    /// distance. Compare the actual paths using the height of the label, up to
    /// the same limit used for straight rays. Do not reposition either stroke.
    mutating func reserveGuidedRoom(above: Branch, font: CGFloat) {
        let baseline = labelCurve(clearance: 8 + (start == end ? 0 : end / 2))
        guard baseline.length > 0 else { return }
        let cap = baseline.length * 0.65
        let half = max(1, font / 2)
        let radius = half + max(above.start, above.end) / 2 + 3
        let steps = max(8, min(64, Int(ceil(cap / max(4, half / 2)))))
        for i in (0...steps).reversed() {
            let outward = 0.65 * CGFloat(i) / CGFloat(steps)
            let sample = baseline.at(reversed ? 1 - outward : outward)
            if above.curve.distance(to: sample.offset(half)) <= radius {
                forkInset = min(cap, cap * CGFloat(i + 1) / CGFloat(steps))
                break
            }
        }
    }

    public var reversed: Bool { curve.points[0].x > curve.points[curve.points.count - 1].x }
    public func width(at fraction: CGFloat) -> CGFloat { start + (end - start) * fraction }

    /// Work in reading order. First find the upper edge of the taper, then
    /// follow that edge's normal. Reusing the center tangent shears steep labels.
    public func labelCurve(clearance: CGFloat = 8) -> Curve {
        if let anchor = horizontalStart, let endPoint = curve.points.last {
            let y = endPoint.y - clearance - max(start, end) * 0.5
            return Curve(
                points: [
                    CGPoint(x: min(anchor.x, endPoint.x), y: y), CGPoint(x: max(anchor.x, endPoint.x), y: y),
                ], smooth: false)
        }
        let n = curve.points.count
        guard n > 1 else { return curve }
        let rim: [CGPoint]
        if start == end {
            rim = reversed ? curve.points.reversed() : curve.points
        } else {
            let border = curve.outline(start: start, end: end)
            rim = reversed ? Array(border.suffix(n)) : Array(border.prefix(n))
        }
        let gap = clearance + (start == end ? end / 2 : 0)
        var points = [CGPoint]()
        for i in 1..<n {
            let a = rim[i - 1], b = rim[i]
            let tangent = a.direction(to: b)
            func offset(_ p: CGPoint) -> CGPoint { CurveSample(position: p, tangent: tangent).offset(gap) }
            if i == 1 { points.append(offset(a)) }
            points.append(offset(a.interpolate(to: b, fraction: 0.5)))
            if i == n - 1 { points.append(offset(b)) }
        }
        return Curve(points: points, smooth: false)
    }

    /// Amount of the label path obscured by the central idea.
    public func labelObstruction(on label: Curve) -> CGFloat {
        guard let obstruction else { return 0 }
        var low: CGFloat = 0, high: CGFloat = 1
        for _ in 0..<18 {
            let mid = (low + high) / 2
            if obstruction.contains(label.at(reversed ? 1 - mid : mid).position) { low = mid } else { high = mid }
        }
        return low * label.length
    }

    public func atScale(_ factor: CGFloat) -> Branch {
        let minimum = 1 / max(factor, 0.001)
        return Branch(
            curve: curve, start: start > 0 ? max(minimum, start) : 0,
            end: end > 0 ? max(minimum, end) : 0, visibleStart: visibleStart, obstruction: obstruction,
            horizontalStart: horizontalStart, forkInset: forkInset)
    }
}

public struct BranchLayout: Sendable {
    public let index: GraphIndex
    public let branches: [IdeaID: Branch]

    public init(_ map: MindMap, resolution: CGFloat? = nil) throws {
        let index = try map.index()
        self.index = index
        var paths: [IdeaID: Branch] = [:]
        var fans = [IdeaID: [(id: IdeaID, left: Bool, angle: CGFloat, font: CGFloat)]]()
        var guidedForks = Set<IdeaID>()
        var adjustable = Set<IdeaID>()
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
            if parent.kind == .box || parent.kind == .flow {
                from.x += sign * BoxGeometry(parent).attachment.width / 2
            }
            if tip.kind == .box || tip.kind == .flow { to.x -= sign * BoxGeometry(tip).attachment.width / 2 }
            let profile = tip.attributes["organic"].flatMap(Int.init) ?? map.theme.organic
            let anchors: [CGPoint]
            let nativeCurve = !legacy && tip.guides.isEmpty && (1...3).contains(profile)
            if nativeCurve {
                anchors = Self.fan(from: from, to: to, center: primary ? parent.size : nil, profile: profile)
            } else if tip.guides.isEmpty {
                anchors = Self.anchors(from: from, to: to, primary: primary, profile: profile)
            } else {
                let relative = tip.attributes["relativeControls"] == "true"
                let handles = relative ? tip.guides.map { Self.resolve($0, from: from, to: to) } : tip.guides
                anchors = [from] + handles + [to]
            }
            let curve = Curve(points: anchors, smooth: profile != 4, pixelScale: legacy ? resolution : nil)
            let level = index.depth[id] ?? 1
            let continues = (index.children[id] != nil && !tip.collapsed) || (!legacy && tip.kind == .box)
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
            // The incoming serialized stroke can be a stale rendering cache.
            // Interchange maps derive both endpoints from the current topology.
            let inherit = legacy && tip.attributes["manualStroke"] != "true"
            var horizontalStart: CGPoint?
            if (profile == 4 || profile == 5), tip.guides.isEmpty,
                !legacy || map.theme.rules?.graphics != nil || tip.attributes["manualStroke"] == "true",
                let last = anchors.last
            {
                for point in anchors.dropLast().reversed() {
                    if abs(point.y - last.y) > 0.01 { break }
                    if abs(point.x - last.x) > 24 { horizontalStart = point }
                }
            }
            // A stored control polygon can describe the same shoulder as
            // an automatic branch. Keep its writing space when reopening a
            // fixed stroke. Only freely drawn curves use the collision search.
            let shoulder =
                nativeCurve
                || (legacy && !inherit && (1...3).contains(profile)
                    && Self.followsFan(anchors, primary: primary, size: parent.size, profile: profile))
            if !inherit, !shoulder, !tip.guides.isEmpty, tip.kind == .branch, tip.labelOffset == nil {
                guidedForks.insert(parentID)
                adjustable.insert(id)
            }
            if profile == 6, tip.guides.isEmpty,
                (!legacy || map.theme.rules?.graphics != nil || tip.attributes["manualStroke"] == "true")
            {
                let angle = atan2(to.y - from.y, abs(to.x - from.x))
                fans[parentID, default: []].append((id, sign < 0, angle, tip.style.fontSize))
            }
            paths[id] = Branch(
                curve: curve, start: inherit ? baseWidth : (tip.style.startWidth ?? baseWidth),
                end: inherit ? tipWidth : (tip.style.endWidth ?? tipWidth), visibleStart: fraction,
                obstruction: primary ? CGRect(center: parent.position, size: parent.size) : nil,
                horizontalStart: horizontalStart)
            if shoulder && !primary {
                let width = abs(to.x - from.x)
                let inset = Self.bendInset(height: abs(to.y - from.y))
                let leave = max(width * 0.52, width - inset)
                paths[id]?.forkInset = max(0, curve.length - leave)
            }
        }
        for group in fans.values where group.count > 1 {
            let rays = group.sorted { $0.left == $1.left ? $0.angle < $1.angle : $0.left }
            for (prior, current) in zip(rays, rays.dropFirst()) where prior.left == current.left {
                if let above = paths[prior.id] {
                    paths[current.id]?.reserveRoom(
                        above: above, angle: current.angle - prior.angle, font: current.font)
                }
            }
        }
        for parentID in guidedForks {
            guard let siblings = index.children[parentID], siblings.count > 1 else { continue }
            let ordered = siblings.compactMap { id -> (id: IdeaID, left: Bool, angle: CGFloat)? in
                guard let path = paths[id], let a = path.curve.points.first, let b = path.curve.points.last else {
                    return nil
                }
                return (id, path.reversed, atan2(b.y - a.y, abs(b.x - a.x)))
            }.sorted { $0.left == $1.left ? $0.angle < $1.angle : $0.left }
            for (prior, next) in zip(ordered, ordered.dropFirst()) where prior.left == next.left {
                guard let above = paths[prior.id], let i = index.positions[next.id] else { continue }
                let tip = map.ideas[i]
                guard adjustable.contains(next.id) else { continue }
                let height = max(tip.style.fontSize, tip.styledTitle?.map(\.size).max() ?? 0)
                paths[next.id]?.reserveGuidedRoom(above: above, font: height)
            }
        }
        branches = paths
    }

    public func frame(for picture: Picture, in map: MindMap) -> CGRect {
        guard let owner = picture.owner, let slot = index.positions[owner] else { return picture.frame }
        let idea = map.ideas[slot]
        let delta = CGSize(width: picture.offset.x, height: picture.offset.y)
        if picture.relative, let branch = branches[owner] {
            let sample =
                map.metadata["model"] == nil
                ? branch.curve.at(picture.frame.origin.x) : branch.curve.onChord(picture.frame.origin.x)
            let center = sample.offset(picture.frame.origin.y * (branch.reversed ? -1 : 1))
            return CGRect(center: center.offset(by: delta), size: picture.frame.size)
        }
        let origin = CGRect(center: idea.position, size: idea.size).origin
        // A nonrelative offset belongs to the label, not to the child rectangle.
        return picture.frame.offsetBy(dx: origin.x, dy: origin.y)
    }

    /// An interchange guide uses distance along the chord and a signed normal displacement.
    public static func resolve(_ guide: CGPoint, from: CGPoint, to: CGPoint) -> CGPoint {
        let anchor = from.interpolate(to: to, fraction: guide.x)
        return CurveSample(position: anchor, tangent: from.direction(to: to)).offset(-guide.y)
    }

    static func bendInset(height: CGFloat) -> CGFloat {
        min(104, 32 + height * 0.54)
    }

    private static func followsFan(_ anchors: [CGPoint], primary: Bool, size: CGSize, profile: Int) -> Bool {
        guard let a = anchors.first, let b = anchors.last else { return false }
        let expected = fan(from: a, to: b, center: primary ? size : nil, profile: profile)
        if expected.count == 2, anchors.count == 3 {
            return anchors[1].distance(to: a.interpolate(to: b, fraction: 0.5)) < 0.001
        }
        return anchors.count == expected.count && zip(anchors, expected).allSatisfy { $0.distance(to: $1) < 0.001 }
    }

    /// Native automatic controls give parallel labels a shared shoulder,
    /// independent of the length of the text at the tip. A central idea has
    /// room for a picture on top before the first turn away from the box.
    package static func fan(from p: CGPoint, to q: CGPoint, center: CGSize?, profile: Int) -> [CGPoint] {
        let width = abs(q.x - p.x), dy = q.y - p.y, height = abs(dy)
        guard width > 48, height > 0.1 else { return [p, q] }
        let side: CGFloat = q.x > p.x ? 1 : -1
        func at(_ x: CGFloat, _ fraction: CGFloat) -> CGPoint {
            CGPoint(x: p.x + side * x, y: p.y + dy * fraction)
        }
        if let center {
            let lead = min(width * 0.4, max(12, center.width * 0.42))
            let span = width - lead
            let out = min(0.13, max(6, center.height * 0.23) / height)
            return [
                p, at(lead, out), at(lead + span * 0.21, 0.24), at(lead + span * 0.64, 0.78),
                at(lead + span * 0.84, 0.96), q,
            ]
        }
        let span = min(width * 0.68, 124)
        let shoulder: CGFloat = profile == 3 ? 0.52 : profile == 2 ? 0.39 : 0.31
        let ratio: CGFloat = profile == 3 ? 0.68 : profile == 2 ? 0.75 : 0.79
        return [
            p, at(span * 0.13, ratio * 0.42), at(span * shoulder, ratio),
            at(span * 0.82, 0.943), at(span, 0.97), at(span + (width - span) * 0.53, 0.995), q,
        ]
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
