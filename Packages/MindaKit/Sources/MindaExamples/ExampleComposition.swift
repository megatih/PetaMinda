import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender

/// The recipe determines the visual vocabulary. All resulting shapes, positions,
/// pictures and type remain ordinary editable map content.
enum ExampleComposition: String, Decodable, Sendable {
    case wings, petals, orbit, ribbon, talk, cards, sequence, columns

    var panel: Bool { self == .cards || self == .sequence }

    var artWidth: CGFloat {
        switch self {
        case .orbit: 182
        case .cards, .sequence: 190
        case .columns: 178
        case .ribbon: 188
        case .wings, .talk, .petals: 194
        }
    }

    private var centralShape: String {
        switch self {
        case .orbit: "boxEllipse"
        case .ribbon: "boxWaveRectangle"
        case .talk: "boxCallout"
        case .petals: "boxCloud"
        default: "rectangle"
        }
    }

    func configure(_ look: inout MapDesign, profile: Int) {
        look.colors.matchText = true
        let paper = look.colors.paper
        look.colors.branches = look.colors.branches.map { readableInk($0, on: paper) }
        look.type.titleSize = 32
        look.type.headingSize = panel ? 26 : 29
        look.type.bodySize = self == .talk ? 25 : 23
        look.type.strongHeading = true
        look.type.strongTitle = true
        look.graphics.rounded = true
        look.graphics.organic = self == .columns ? 5 : profile
        look.graphics.widths =
            switch self {
            case .cards: [26, 9, 4, 2.5]
            case .columns: [16, 7, 3.5, 2]
            case .sequence: [23, 8, 3.5, 2]
            case .petals: [33, 10, 4, 2.2]
            case .talk: [26, 9, 3, 2]
            case .ribbon: [21, 6, 3.5, 2.5]
            case .orbit: [27, 8.5, 4, 2.75]
            case .wings: [25, 8, 3.5, 2]
            }
        look.layout.compact = true
        look.layout.balanced = false
        look.layout.spacing = self == .talk ? 2.1 : 1.7
    }

    func finish(_ map: inout MindMap) throws {
        let root = map.ideas[0]
        // The illustration and its live caption occupy one central shape.
        // Spacing belongs to the document so a saved copy keeps the composition.
        let inset: CGFloat = self == .orbit ? 6 : 14
        let caption: CGFloat = root.title.contains("\n") ? 92 : 57
        let top = artWidth + inset
        let width: CGFloat = max(276, CGFloat(root.title.split(separator: "\n").map(\.count).max() ?? 0) * 18 + 40)
        map.ideas[0].size = CGSize(width: width, height: top + caption)
        map.ideas[0].attributes["spacingTop"] = String(Int(top))
        map.ideas[0].style.shape = centralShape
        map.ideas[0].style.ink = root.style.fill
        map.ideas[0].style.strokeWidth = 4
        let paper = map.theme.paper
        map.ideas[0].style.fill = paper
        // A dark theme's panel color can be too close to its paper for
        // the caption, even when a lighter version passes the body minimum.
        let captionInk =
            DesignColors.contrast(root.style.fill, paper) >= 7
            ? root.style.fill : (map.theme.rules?.colors?.text ?? root.style.fill)
        map.ideas[0].style.text = readableInk(captionInk, on: paper)
        let tree = try map.index()
        for i in map.ideas.indices.dropFirst() {
            let depth = tree.depth[map.ideas[i].id] ?? 1
            if depth > 2 { map.ideas[i].style.fontSize = max(17, 26 - CGFloat(depth) * 2) }
        }
        let labels = try MapScene.measuredLabels(map)
        for i in map.ideas.indices.dropFirst() {
            var item = map.ideas[i]
            let first = item.parent == root.id
            item.style.text = item.style.ink
            if first {
                item.style.alignment = "end"
                if panel {
                    item.kind = .box
                    let width = (labels[item.id]?.width ?? 160) + 36
                    item.size = CGSize(width: max(150, width), height: 158)
                    item.style.alignment = "center"
                    item.style.strokeWidth = 4
                    item.attributes["spacingTop"] = "100"
                }
            }
            if item.kind == .box && !first {
                let estimate = max(127, labels[item.id]?.width ?? CGFloat(item.title.count) * 11)
                item.size = CGSize(width: estimate + 32 + CGFloat(item.icons.count) * 32, height: 46)
                item.style.bold = true
                if self == .talk && item.flowSymbol == nil { item.style.shape = "rectangle" }
                if self == .petals { item.style.shape = "boxEllipse" }
                item.style.text = readableInk(item.style.ink, on: paper)
                if item.flowSymbol == .decision {
                    item.size = CGSize(width: max(225, item.size.width * 1.9), height: 108)
                }
                item.style.strokeWidth = 2.6
            }
            if item.kind == .box {
                item.style.fill = paper
                item.style.text = readableInk(item.style.ink, on: paper)
            }
            map.ideas[i] = item
        }
    }

    /// Darken or lighten an accent as needed without throwing its hue away.
    private func readableInk(_ ink: String, on paper: String) -> String {
        let target = DesignColors.readable(ink, on: paper)
        guard ink != target, let original = Int(ink.dropFirst(), radix: 16) else { return target }
        let limit = target == "#000000" ? 0 : 255
        for step in 1...10 {
            var result = "#"
            for shift in [16, 8, 0] {
                let channel = (original >> shift) & 255
                let value = channel + (limit - channel) * step / 10
                result += String(format: "%02X", value)
            }
            if DesignColors.contrast(result, paper) >= 4.5 { return result }
        }
        return target
    }

    /// Give comparison columns a separate elbow for every category. The
    /// outer paths turn sooner, so that their colors stay distinct all the
    /// way from the edge of the title to the start of the heading.
    private func elbow(_ end: CGPoint, hub: CGSize, rank: Int, count: Int) -> [CGPoint] {
        let step = min(26, hub.height * 0.74 / CGFloat(max(1, count - 1)))
        let y = (CGFloat(rank) - CGFloat(count - 1) * 0.5) * step
        let lane = CGFloat(min(rank, count - 1 - rank))
        let x = hub.width / 2 + 52 + lane * 43
        func point(_ distance: CGFloat, _ height: CGFloat) -> CGPoint {
            CGPoint(x: end.x < 0 ? -distance : distance, y: height)
        }
        let first = point(hub.width / 2 - 12, y)
        let turn: CGFloat = end.y > y ? 1 : -1
        if abs(end.y - y) < 56 { return [first, point(x - 16, y), point(x + 20, end.y), point(x + 42, end.y)] }
        return [
            first, point(x - 22, y), point(x - 5, y + turn * 5), point(x, y + turn * 22),
            point(x, (end.y + y) / 2), point(x, end.y - turn * 22), point(x + 5, end.y - turn * 5),
            point(x + 22, end.y), point(x + 45, end.y),
        ]
    }

    func place(_ map: inout MindMap) throws {
        let graph = try map.index()
        var sizes = try MapScene.measuredLabels(map)
        for item in map.ideas where item.kind == .branch {
            var bounds = sizes[item.id] ?? .zero
            let level = graph.depth[item.id] ?? 0
            let secondary: CGFloat = self == .columns ? 150 : 70
            let primary: CGFloat = self == .orbit || self == .petals ? 235 : 201
            bounds.width = max(bounds.width, level == 1 ? primary : level == 2 ? secondary : 42)
            if let parent = item.parent, let slot = graph.positions[parent], map.ideas[slot].kind == .box {
                bounds.width += 44
            }
            sizes[item.id] = bounds
        }
        // Keep spoken order in the outline, deck and reading columns.
        // Split at the nearest half by leaf count, never mid-section.
        let ordered = graph.children[map.ideas[0].id] ?? []
        let weights = ordered.map { id in
            graph.descendants(of: [id]).filter { graph.children[$0] == nil }.count
        }
        let total = weights.reduce(0, +)
        var running = 0, split = 0, distance = Int.max
        for (index, weight) in weights.enumerated() {
            running += weight
            let imbalance = abs(total - 2 * running)
            if imbalance < distance { split = index + 1; distance = imbalance }
        }
        for (index, id) in ordered.enumerated() {
            guard let slot = graph.positions[id] else { throw MapError.invalidGraph }
            map.ideas[slot].position.x = index < split ? -1 : 1
        }
        try map.arrange(measuring: sizes)
        let hub = map.ideas[0]
        if let first = map.pictures.first {
            // A native central shape is above the normal picture plane.
            // Raise only its illustration. User-inserted pictures keep their own order.
            map.pictures[0].layer = 7
            map.pictures[0].frame.origin = CGPoint(
                x: (hub.size.width - first.frame.width) / 2,
                y: BoxGeometry(hub).textArea.minY - BoxGeometry(hub).content.minY - first.frame.height)
        }
        if panel {
            let positions = graph.positions
            for i in map.pictures.indices.dropFirst() {
                guard let id = map.pictures[i].owner, let slot = positions[id] else { throw MapError.invalidGraph }
                let image = map.pictures[i].frame
                let width = map.ideas[slot].size.width
                map.pictures[i].frame.origin = CGPoint(x: (width - image.width) / 2, y: 5)
            }
        }
        let mains = graph.children[hub.id] ?? []
        let span = max(1, map.ideas.map { abs($0.position.y) }.max() ?? 0)
        for (sequence, id) in mains.enumerated() {
            guard let slot = graph.positions[id] else { throw MapError.invalidGraph }
            let p = map.ideas[slot].position
            let direction: CGFloat = p.x > 0 ? 1 : -1
            var dx: CGFloat = 0
            var dy: CGFloat = 0
            // Move the complete subtree to retain the measured local runs at each fork.
            switch self {
            case .orbit, .petals:
                dx = max(-88, 117 - abs(p.y) * 0.43)
                dy = p.y * 0.09
            case .ribbon:
                dx = sequence.isMultiple(of: 3) ? 78 : -29
                dy = p.y * 0.06 + direction * 56
            case .talk:
                dx = max(-42, 51 - abs(p.y) * 0.36)
                dy = p.y * 0.16
            case .columns:
                dx = 32
            case .cards, .sequence, .wings: break
            }
            if self == .sequence {
                dx = sequence.isMultiple(of: 2) ? 38 : 0
                dy = p.y * 0.08
            }
            if self == .columns {
                let rank = sequence < split ? sequence : sequence - split
                let count = sequence < split ? split : mains.count - split
                map.ideas[slot].guides = elbow(p, hub: hub.size, rank: rank, count: count)
            }
            // A short vocabulary map needs a wider fan than a dense lesson.
            // A common vertical scale preserves the order of sibling branches.
            if span < 260 && abs(p.y) > 30 {
                dy += (p.y > 0 ? 1 : -1) * (260 - span)
            }
            if dx != 0 || dy != 0 {
                for leaf in graph.descendants(of: [id]).union([id]) {
                    guard let index = graph.positions[leaf] else { throw MapError.invalidGraph }
                    map.ideas[index].position.x += dx * direction
                    map.ideas[index].position.y += dy
                }
            }
        }
        // Join a single example to its parent with a gentle bend so the two
        // words read as associations, even when their old baselines coincided.
        for i in map.ideas.indices {
            guard let parent = map.ideas[i].parent, graph.children[parent]?.count == 1,
                graph.children[map.ideas[i].id] == nil, map.ideas[i].kind == .branch
            else { continue }
            let y = map.ideas[i].position.y
            map.ideas[i].position.y += (y < 0 ? -1 : 1) * (span < 220 ? 39 : 13)
        }
    }
}
