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
        ideas.append(item)
        return item.id
    }

    public mutating func translate(_ selection: Set<IdeaID>, by delta: CGSize) throws {
        let moved = try index().descendants(of: selection)
        guard selection.isSubset(of: moved), !moved.isEmpty else { throw MapError.missingIdea }
        for i in ideas.indices {
            let target = moved.contains(ideas[i].id)
            let source = ideas[i].parent.map(moved.contains) == true
            if target {
                ideas[i].position = ideas[i].position.offset(by: delta)
                ideas[i].targetPoint = ideas[i].targetPoint?.offset(by: delta)
            }
            if source { ideas[i].sourcePoint = ideas[i].sourcePoint?.offset(by: delta) }
            if source && target && ideas[i].attributes["relativeControls"] != "true" {
                ideas[i].guides = ideas[i].guides.map { $0.offset(by: delta) }
            }
        }
    }

    public mutating func remove(_ selection: Set<IdeaID>) throws {
        let deleted = try index().descendants(of: selection)
        guard selection.isSubset(of: deleted), !deleted.isEmpty else { throw MapError.missingIdea }
        guard deleted.count < ideas.count else { throw MapError.lastRoot }
        ideas.removeAll { deleted.contains($0.id) }
        pictures.removeAll { $0.owner.map(deleted.contains) == true }
        connections.removeAll { deleted.contains($0.from) || deleted.contains($0.to) }
    }
}
