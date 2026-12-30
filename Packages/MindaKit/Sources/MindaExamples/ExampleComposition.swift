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
        case .orbit: 210
        case .cards, .sequence: 190
        case .columns: 158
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
        look.type.titleSize = self == .columns ? 26 : 30
        look.type.headingSize = panel ? 22 : 24
        look.type.bodySize = self == .talk ? 21 : 19
        look.type.strongHeading = true
        look.type.strongTitle = true
        look.graphics.rounded = self != .sequence && self != .columns
        look.graphics.organic = self == .columns ? 5 : (self == .sequence ? 4 : profile)
        look.graphics.widths =
            switch self {
            case .cards: [26, 9, 4, 2.5]
            case .columns: [10, 6, 3, 2]
            case .sequence: [8, 5, 3, 2]
            case .petals: [33, 10, 4, 2.2]
            case .talk: [26, 9, 3, 2]
            case .ribbon: [21, 6, 3.5, 2.5]
            case .orbit: [27, 8.5, 4, 2.75]
            case .wings: [25, 8, 3.5, 2]
            }
        look.layout.compact = true
        look.layout.balanced = false
        look.layout.spacing = self == .talk ? 1.6 : self == .sequence ? 1.24 : 1
    }

    func finish(_ map: inout MindMap) throws {
        let root = map.ideas[0]
        map.ideas[0].size = CGSize(width: self == .orbit ? 254 : 278, height: root.title.contains("\n") ? 104 : 74)
        map.ideas[0].style.shape = centralShape
        map.ideas[0].style.strokeWidth = 0
        let tree = try map.index()
        let labels = try MapScene.measuredLabels(map)
        let paper = map.theme.paper
        for i in map.ideas.indices.dropFirst() {
            var item = map.ideas[i]
            let first = item.parent == root.id
            if first {
                item.style.alignment = "end"
                if panel {
                    item.kind = .box
                    let width = (labels[item.id]?.width ?? 160) + 36
                    item.size = CGSize(width: max(182, width), height: 154)
                    item.style.alignment = "center"
                    item.style.strokeWidth = 4
                    item.attributes["spacingTop"] = "100"
                }
                if self == .sequence {
                    item.attributes["boxBorder"] = item.style.ink
                    item.style.text = readableInk(item.style.ink, on: paper)
                    item.style.ink = map.ideas[0].style.fill
                } else if self != .wings {
                    item.style.text = readableInk(item.style.ink, on: paper)
                }
            } else if self == .sequence && tree.depth[item.id] == 2 {
                item.kind = .box
            }
            if item.kind == .box && !first {
                let estimate = max(127, labels[item.id]?.width ?? CGFloat(item.title.count) * 11)
                item.size = CGSize(width: estimate + 32 + CGFloat(item.icons.count) * 32, height: 46)
                item.style.bold = true
                if self == .talk { item.style.shape = "boxCallout" }
                if self == .petals { item.style.shape = "boxEllipse" }
                item.style.text = readableInk(item.style.ink, on: paper)
                item.style.strokeWidth = 2.6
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
            let secondary: CGFloat = self == .columns ? 186 : (self == .ribbon ? 94 : 111)
            let primary: CGFloat = self == .orbit || self == .petals ? 278 : 246
            bounds.width = max(bounds.width, level == 1 ? primary : level == 2 ? secondary : 78)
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
            let crown = BoxGeometry(hub).envelope.minY
            map.pictures[0].frame.origin.y = crown + hub.size.height / 2 - first.frame.height - 5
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
            if self == .sequence && abs(p.y) > 0.01 {
                // A single color for the shared spine of a sequence.
                let stemX = direction * (hub.size.width / 2 + 49)
                map.ideas[slot].guides = [CGPoint(x: stemX, y: 0), CGPoint(x: stemX, y: p.y)]
            }
            if self == .columns {
                let rank = sequence < split ? sequence : sequence - split
                let count = sequence < split ? split : mains.count - split
                map.ideas[slot].guides = elbow(p, hub: hub.size, rank: rank, count: count)
            }
            if dx != 0 || dy != 0 {
                for leaf in graph.descendants(of: [id]).union([id]) {
                    guard let index = graph.positions[leaf] else { throw MapError.invalidGraph }
                    map.ideas[index].position.x += dx * direction
                    map.ideas[index].position.y += dy
                }
            }
        }
    }
}
