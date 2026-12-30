import CoreGraphics
import MindaCore

/// Two walks over visible ideas. Avoid a recursive call stack on imported outlines.
private struct TreePlan {
    let tree: GraphIndex
    let settings: MapArrangement
    let nativeProfile: Int?
    let nodes: [Idea]
    let measurements: [IdeaID: CGSize]
    var heights = [IdeaID: CGFloat]()
    var widths = [IdeaID: CGFloat]()
    var destinations = [IdeaID: CGPoint]()
    var gap: CGFloat { (settings.compact ? 14 : 32) * settings.spacing }

    init(_ map: MindMap, measuring: [IdeaID: CGSize]) throws {
        tree = try map.index()
        settings = map.arrangement
        nativeProfile = map.metadata["model"] == nil ? map.theme.organic : nil
        nodes = map.ideas
        measurements = measuring
        var pictureSizes: [IdeaID: CGSize] = [:]
        for picture in map.pictures {
            guard let id = picture.owner else { continue }
            var size = pictureSizes[id] ?? .zero
            size.height = max(size.height, picture.frame.height)
            size.width = max(size.width, picture.frame.width)
            pictureSizes[id] = size
        }
        for id in tree.visible.reversed() {
            guard let slot = tree.positions[id] else { continue }
            let node = nodes[slot]
            let icons = CGFloat(node.icons.count) * 37
            let approximate = min(3200, CGFloat(node.title.count) * node.style.fontSize * 0.68)
            let text = measurements[id] ?? CGSize(width: approximate, height: node.style.fontSize * 1.3)
            let art = pictureSizes[id] ?? .zero
            let box = BoxGeometry(node).envelope.size
            let contentHeight = max(box.height, 48, text.height + 24, art.height + text.height + 20)
            let run = node.kind == .branch ? text.width + icons + 42 : 0
            widths[id] = max(run, art.width + 32, measurements[id]?.width ?? 0)
            let group = children(of: id)
            let total =
                group.reduce(CGFloat.zero) { $0 + (heights[$1] ?? 0) }
                + CGFloat(max(0, group.count - 1)) * gap
            heights[id] = max(contentHeight, total)
        }
    }

    func children(of id: IdeaID) -> [IdeaID] {
        (tree.children[id] ?? []).filter { heights[$0] != nil }
    }

    func originalSide(_ id: IdeaID) -> CGFloat {
        guard let child = tree.positions[id], let p = tree.parents[id], let parent = tree.positions[p] else {
            return 1
        }
        return nodes[child].position.x < nodes[parent].position.x ? -1 : 1
    }

    mutating func plan(root: IdeaID) {
        guard let slot = tree.positions[root] else { return }
        let pivot = nodes[slot]
        guard pivot.kind != .flow else { return }
        var pending: [(IdeaID, CGFloat)] = [(root, originalSide(root))]
        while let (key, side) = pending.popLast() {
            guard let index = tree.positions[key] else { continue }
            let parent = nodes[index]
            let anchor = destinations[key] ?? parent.position
            let ids = children(of: key)
            var left: [IdeaID] = [], right: [IdeaID] = []
            var before: CGFloat = 0, after: CGFloat = 0
            for id in ids {
                let west: Bool
                if parent.parent != nil {
                    west = side < 0
                } else if !settings.balanced || tree.positions[id].map({ nodes[$0].pinned }) == true {
                    west = originalSide(id) < 0
                } else {
                    west = before < after
                }
                if west {
                    left.append(id); before += (heights[id] ?? 0) + gap
                } else {
                    right.append(id); after += (heights[id] ?? 0) + gap
                }
            }
            for (group, extent, direction) in [(left, before, CGFloat(-1)), (right, after, CGFloat(1))]
            where !group.isEmpty {
                var y = anchor.y - (settings.centered ? max(0, extent - gap) / 2 : 0)
                let firstWidth = BoxGeometry(parent).envelope.width / 2
                let minimum: CGFloat = settings.compact ? 92 : 148
                let spacing = (settings.compact ? 10.0 : 42.0) * settings.spacing
                for id in group {
                    guard let i = tree.positions[id] else { continue }
                    let idea = nodes[i]
                    let height = heights[id] ?? 0
                    let childWidth = BoxGeometry(idea).envelope.width / 2
                    var reach = max(minimum, widths[id] ?? minimum) + spacing
                    let delta = abs(y + height / 2 - anchor.y)
                    if let nativeProfile, parent.parent != nil, idea.kind == .branch,
                        (1...3).contains(idea.attributes["organic"].flatMap(Int.init) ?? nativeProfile)
                    {
                        // The typesetter reserves the curved part adjacent to a fork.
                        // Keep the useful span independent of a sibling's title length.
                        let lead = BranchLayout.bendInset(height: delta)
                        reach = max(reach, (widths[id] ?? 0) + lead - 12 + spacing)
                    }
                    let dx = direction * (firstWidth + childWidth + reach)
                    let point = CGPoint(x: anchor.x + dx, y: y + height / 2)
                    y += height + gap
                    if !idea.pinned { destinations[id] = point }
                    pending.append((id, direction))
                }
            }
        }
    }
}

extension MindMap {
    public mutating func arrange(from selection: Set<IdeaID>? = nil, measuring: [IdeaID: CGSize] = [:]) throws {
        var plan = try TreePlan(self, measuring: measuring)
        let index = plan.tree
        let roots: [IdeaID]
        if let selection {
            guard !selection.isEmpty, selection.isSubset(of: index.visible) else { throw MapError.missingIdea }
            roots = index.topmost(in: selection)
        } else {
            roots = index.roots.filter { plan.heights[$0] != nil }
        }
        for root in roots { plan.plan(root: root) }
        guard plan.destinations.values.allSatisfy(\.isMapPoint) else { throw MapError.limitExceeded }
        for (id, destination) in plan.destinations {
            guard let i = index.positions[id] else { continue }
            ideas[i].position = destination
            ideas[i].guides = []
            ideas[i].sourcePoint = nil
            ideas[i].targetPoint = nil
            ideas[i].labelOffset = nil
            ideas[i].attributes["relativeControls"] = nil
        }
    }
}

public enum ArrangementCommand: String, CaseIterable, Sendable {
    case left = "Align Left"
    case center = "Align Centers Horizontally"
    case right = "Align Right"
    case top = "Align Top"
    case middle = "Align Centers Vertically"
    case bottom = "Align Bottom"
    case horizontal = "Distribute Horizontally"
    case vertical = "Distribute Vertically"

    public var minimum: Int { self == .horizontal || self == .vertical ? 3 : 2 }
}

extension MindMap {
    public mutating func align(
        _ selection: Set<IdeaID>, using action: ArrangementCommand, frames: [IdeaID: CGRect]
    ) throws {
        let index = try index()
        let members = index.topmost(in: selection)
        guard members.count >= action.minimum, selection.isSubset(of: index.visible) else {
            throw MapError.missingIdea
        }
        let boxes = try members.map { id -> (id: IdeaID, box: CGRect) in
            guard let box = frames[id], !box.isNull else { throw MapError.missingIdea }
            return (id, box)
        }
        let all = boxes.reduce(CGRect.null) { $0.union($1.box) }
        var shifts = [IdeaID: CGSize]()
        let x = action == .horizontal
        if x || action == .vertical {
            let sorted = boxes.sorted { a, b in x ? a.box.midX < b.box.midX : a.box.midY < b.box.midY }
            func span(_ area: CGRect) -> CGFloat { x ? area.width : area.height }
            let gap = (span(all) - boxes.reduce(0) { $0 + span($1.box) }) / CGFloat(boxes.count - 1)
            var cursor = x ? all.minX : all.minY
            for (id, box) in sorted {
                shifts[id] = CGSize(width: x ? cursor - box.minX : 0, height: x ? 0 : cursor - box.minY)
                cursor += span(box) + gap
            }
        } else {
            for (id, box) in boxes {
                var delta = CGSize.zero
                switch action {
                case .left: delta.width = all.minX - box.minX
                case .center: delta.width = all.midX - box.midX
                case .right: delta.width = all.maxX - box.maxX
                case .top: delta.height = all.minY - box.minY
                case .middle: delta.height = all.midY - box.midY
                case .bottom: delta.height = all.maxY - box.maxY
                default: break
                }
                shifts[id] = delta
            }
        }
        try translateSubtrees(shifts)
    }
}
