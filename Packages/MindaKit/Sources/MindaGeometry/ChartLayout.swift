import Foundation
import MindaCore

/// A chart may combine horizontal managers, a direct stack of reports and
/// balanced columns. Geometry is independent of the window and zoom level.
private struct ReportBlock {
    static let width: CGFloat = 208, height: CGFloat = 86, gap: CGFloat = 28, step: CGFloat = 57,
        indent: CGFloat = 64
    var size = CGSize(width: width, height: height)
    var anchor = width / 2
    var children = [IdeaID: CGPoint]()
    var rails = [IdeaID: CGFloat]()

    static func row(_ ids: [IdeaID], _ sizes: [IdeaID: CGSize], _ centers: [IdeaID: CGFloat]) -> Self {
        var block = Self()
        var x: CGFloat = 0
        for id in ids {
            guard let size = sizes[id] else { continue }
            block.children[id] = CGPoint(x: x, y: height + step)
            x += size.width + gap
            block.size.height = max(block.size.height, height + step + size.height)
        }
        block.size.width = max(width, x - gap)
        let a = ids.first.flatMap { centers[$0] } ?? width / 2
        let b = ids.last.map { (block.children[$0]?.x ?? 0) + (centers[$0] ?? width / 2) } ?? width / 2
        block.anchor = (a + b) / 2
        return block
    }

    static func columns(_ ids: [IdeaID], _ sizes: [IdeaID: CGSize], count: Int) -> Self {
        var block = Self()
        let total = ids.reduce(CGFloat.zero) { $0 + (sizes[$1]?.height ?? height) + gap }
        let railOffset: CGFloat = 22
        var remaining = total
        var x: CGFloat = 0
        var first = 0
        for i in 0..<count {
            let goal = remaining / CGFloat(count - i)
            var length: CGFloat = 0, w: CGFloat = width
            let last = ids.count - (count - i - 1)
            while first < last {
                let id = ids[first]
                let child = sizes[id] ?? CGSize(width: width, height: height)
                let next = length + child.height + gap
                if i < count - 1, length > 0, next > goal, abs(length - goal) < abs(next - goal) { break }
                block.children[id] = CGPoint(x: x + indent, y: height + step + length)
                block.rails[id] = x + railOffset
                w = max(w, child.width + indent)
                length = next
                first += 1
            }
            remaining -= length
            block.size.height = max(block.size.height, height + step + length - gap)
            x += w + gap
        }
        block.size.width = max(width, x - gap)
        block.anchor = count == 1 ? width / 2 : block.size.width / 2
        return block
    }

    func score(_ ratio: CGFloat) -> CGFloat {
        max(size.width / ratio, size.height) + 0.015 * (size.width + size.height)
    }
}

extension DiagramGraph {
    mutating func arrangeChart() {
        // A shallow fan of reports needs less horizontal room than a small
        // number of very deep teams. Try several local aspect ratios and keep
        // the most legible complete forest. Explicit choices always win.
        let trials: [CGFloat] = order.count > 1000 ? [0.48] : [0, 0.36, 0.64, 1.05, 1.65]
        var best = CGFloat.infinity
        var links = [DiagramLink]()
        var nodes = [IdeaID: DiagramNode]()
        for ratio in trials {
            var trial = self
            let score = trial.arrangeChart(teams: ratio)
            if score < best {
                best = score
                nodes = trial.nodes
                links = trial.links
            }
        }
        self.nodes = nodes
        self.links = links
    }

    private mutating func arrangeChart(teams ratio: CGFloat) -> CGFloat {
        let width = ReportBlock.width, height = ReportBlock.height
        var sizes = [IdeaID: CGSize]()
        var origins = [IdeaID: CGPoint]()
        var anchors = [IdeaID: CGFloat]()
        var rails = [IdeaID: CGFloat]()
        var isFirstTeam = Set(roots)
        for id in order where isFirstTeam.contains(id) {
            if let kids = children[id], kids.count == 1 { isFirstTeam.insert(kids[0]) }
        }
        for id in order.reversed() {
            var block = ReportBlock()
            if let kids = children[id] {
                switch idea(id).diagram.vertical {
                case true: block = .columns(kids, sizes, count: 1)
                case false: block = .row(kids, sizes, anchors)
                case nil:
                    if isFirstTeam.contains(id) || ratio > 0 {
                        let target: CGFloat = isFirstTeam.contains(id) ? 1.6 : ratio
                        block = .row(kids, sizes, anchors)
                        // Evaluate a bounded number of configurations, keeping
                        // original sibling order within each column.
                        let maxColumns = min(kids.count, 24)
                        for n in 1...maxColumns {
                            let alternate = ReportBlock.columns(kids, sizes, count: n)
                            if alternate.score(target) < block.score(target) { block = alternate }
                        }
                    } else {
                        block = kids.count == 1 ? .row(kids, sizes, anchors) : .columns(kids, sizes, count: 1)
                    }
                }
            }
            sizes[id] = block.size
            anchors[id] = block.anchor
            origins.merge(block.children, uniquingKeysWith: { _, b in b })
            rails.merge(block.rails, uniquingKeysWith: { _, b in b })
        }
        var x: CGFloat = 0
        for root in roots {
            origins[root] = CGPoint(x: x, y: 0)
            x += (sizes[root]?.width ?? 0) + 2 * ReportBlock.gap
        }
        for id in order {
            guard let start = origins[id], let anchor = anchors[id] else { continue }
            let frame = CGRect(x: start.x + anchor - width / 2, y: start.y, width: width, height: height)
            let detail = !idea(id).diagram.subtitle.isEmpty
            let title = CGRect(
                x: frame.minX + 14, y: frame.minY + 12, width: width - 28, height: detail ? 34 : height - 24)
            let subtitle =
                detail ? CGRect(x: frame.minX + 14, y: frame.maxY - 38, width: width - 28, height: 28) : nil
            nodes[id] = DiagramNode(id, .report, frame, title: title, subtitle: subtitle, depth: depth[id] ?? 0)
            for key in children[id] ?? [] {
                origins[key] = origins[key]?.offset(by: CGSize(width: start.x, height: start.y))
            }
            guard let parent = tree.parents[id], let previous = nodes[parent]?.frame else { continue }
            let points: [CGPoint]
            let a = CGPoint(x: previous.midX, y: previous.maxY)
            let middle = previous.maxY + ReportBlock.step / 2
            if let rail = rails[id], let origin = origins[parent] {
                let x = origin.x + rail
                points = [
                    a, CGPoint(x: a.x, y: middle), CGPoint(x: x, y: middle), CGPoint(x: x, y: frame.midY),
                    CGPoint(x: frame.minX, y: frame.midY),
                ]
            } else {
                let b = CGPoint(x: frame.midX, y: frame.minY)
                points = [a, CGPoint(x: a.x, y: middle), CGPoint(x: b.x, y: middle), b]
            }
            links.append(DiagramLink(parent, id, points))
        }
        let totalWidth =
            roots.reduce(CGFloat.zero) { $0 + (sizes[$1]?.width ?? 0) + 2 * ReportBlock.gap } - 2 * ReportBlock.gap
        let maxHeight = roots.compactMap { sizes[$0]?.height }.max() ?? 0
        return max(totalWidth / 1.6, maxHeight) + 0.02 * (totalWidth + maxHeight)
    }
}
