import CoreGraphics
import Foundation

extension MindMap {
    public mutating func modify(_ id: IdeaID, _ body: (inout Idea) throws -> Void) throws {
        guard let slot = ideas.firstIndex(where: { $0.id == id }) else { throw MapError.missingIdea }
        let original = ideas[slot]
        try body(&ideas[slot])
        if original.title != ideas[slot].title {
            if ideas[slot].labelRuns == original.labelRuns { ideas[slot].labelRuns = nil }
            if ideas[slot].richTitle == original.richTitle { ideas[slot].richTitle = nil }
        }
    }

    @discardableResult
    public mutating func add(
        to parentID: IdeaID, kind: IdeaKind = .branch, title: String = "",
        at point: CGPoint? = nil
    ) throws -> IdeaID {
        let index = try index()
        guard let slot = index.positions[parentID] else { throw MapError.missingIdea }
        ideas[slot].collapsed = false
        let parent = ideas[slot]
        let siblings = (index.children[parentID] ?? []).compactMap { index.positions[$0] }.map { ideas[$0] }
        let isPrimary = parent.parent == nil
        let right: Bool
        if let point {
            right = point.x >= parent.position.x
        } else if isPrimary {
            right = siblings.filter { $0.position.x >= parent.position.x }.count * 2 <= siblings.count
        } else {
            right = parent.position.x >= (parent.parent.flatMap { idea($0) }?.position.x ?? 0)
        }
        let side: CGFloat = right ? 1 : -1
        let sameSide = siblings.filter { ($0.position.x >= parent.position.x) == right }
        let length: CGFloat = (isPrimary ? 185 : 145) + parent.size.width / 2 + (kind == .box ? 75 : 0)
        let vertical =
            sameSide.last.map { $0.position.y + max(82, $0.size.height + 32) }
            ?? (parent.position.y - (isPrimary ? 58 : 0))
        let end = CGPoint(x: parent.position.x + side * length, y: vertical)
        var item = Idea(parent: parentID, kind: kind, title: title, position: point ?? end)
        item.order = siblings.count + 1
        item.style.ink = isPrimary ? theme.palette[siblings.count % theme.palette.count] : parent.style.ink
        item.style.fontSize = isPrimary ? 20 : 16
        item.style.bold = isPrimary
        theme.rules?.style(
            &item, depth: (index.depth[parentID] ?? 0) + 1, ink: item.style.ink, paper: theme.paper, local: false)
        ideas.append(item)
        return item.id
    }

    public mutating func translate(_ selection: Set<IdeaID>, by delta: CGSize) throws {
        try translateSubtrees(Dictionary(uniqueKeysWithValues: selection.map { ($0, delta) }))
    }

    /// Apply each subtree displacement in one traversal. An explicit child delta
    /// overrides inheritance without moving its descendants a second time.
    public mutating func translateSubtrees(_ offsets: [IdeaID: CGSize]) throws {
        let graph = try index()
        guard !offsets.isEmpty, offsets.keys.allSatisfy({ graph.positions[$0] != nil }) else {
            throw MapError.missingIdea
        }
        var shift = offsets
        for id in graph.traversal {
            let source = graph.parents[id].flatMap { shift[$0] }
            let target = shift[id] ?? source
            guard let slot = graph.positions[id] else { continue }
            if let delta = target {
                shift[id] = delta
                ideas[slot].position = ideas[slot].position.offset(by: delta)
                ideas[slot].targetPoint = ideas[slot].targetPoint?.offset(by: delta)
            }
            if let delta = source {
                ideas[slot].sourcePoint = ideas[slot].sourcePoint?.offset(by: delta)
                if target == delta && ideas[slot].attributes["relativeControls"] != "true" {
                    ideas[slot].guides = ideas[slot].guides.map { $0.offset(by: delta) }
                }
            }
        }
        for slot in connections.indices where !connections[slot].relative {
            if let delta = shift[connections[slot].from], shift[connections[slot].to] == delta {
                connections[slot].points = connections[slot].points.map { $0.offset(by: delta) }
            }
        }
    }

    public mutating func remove(_ selection: Set<IdeaID>) throws {
        let deleted = try index().descendants(of: selection)
        guard selection.isSubset(of: deleted), !deleted.isEmpty else { throw MapError.missingIdea }
        guard deleted.count < ideas.count else { throw MapError.lastRoot }
        discard(deleted)
    }

    mutating func discard(_ deleted: Set<IdeaID>) {
        ideas.removeAll { deleted.contains($0.id) }
        dropPredecessors(deleted)
        removeSlideTargets(deleted)
        pictures.removeAll { $0.owner.map(deleted.contains) == true }
        connections.removeAll { deleted.contains($0.from) || deleted.contains($0.to) }
        boundaries = boundaries.compactMap { group in
            var kept = group
            kept.members.removeAll(where: deleted.contains)
            return kept.members.isEmpty ? nil : kept
        }
    }
}
