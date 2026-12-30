import CoreGraphics
import Foundation

public enum Insertion: Sendable {
    case child, preceding, following, above, below
}

extension GraphIndex {
    public func ancestors(of ids: Set<IdeaID>) -> Set<IdeaID> {
        var result = Set<IdeaID>()
        for id in ids {
            var cursor = parents[id]
            while let key = cursor, result.insert(key).inserted {
                cursor = parents[key]
            }
        }
        return result
    }

    /// Return selected roots once, in reading order. A selected child travels with its parent.
    public func topmost(in ids: Set<IdeaID>) -> [IdeaID] {
        let group = descendants(of: ids)
        return traversal.filter { ids.contains($0) && parents[$0].map(group.contains) != true }
    }

    public func siblings(of id: IdeaID) -> [IdeaID] {
        guard positions[id] != nil else { return [] }
        return parents[id].map { children[$0] ?? [] } ?? roots
    }
}

extension MindMap {
    mutating func number(_ ids: [IdeaID], using slots: [IdeaID: Int]) {
        for (index, id) in ids.enumerated() {
            if let slot = slots[id] { ideas[slot].order = index + 1 }
        }
    }

    @discardableResult
    public mutating func addRoot(kind: IdeaKind = .central, title: String = "", at point: CGPoint) throws -> IdeaID
    {
        guard [.central, .floating, .flow].contains(kind), point.isMapPoint else { throw MapError.invalidGraph }
        var item = Idea(kind: kind, title: title, position: point)
        item.order = ideas.count
        theme.rules?.style(&item, depth: 0, ink: theme.palette[0], paper: theme.paper, local: false)
        ideas.append(item)
        return item.id
    }

    public mutating func convert(_ id: IdeaID, to kind: IdeaKind) throws {
        try modify(id) { item in
            let root = item.parent == nil
            guard root ? [.central, .floating].contains(kind) : [.box, .branch].contains(kind),
                item.kind != .flow, kind != .branch || item.imageKey == nil
            else { throw MapError.invalidGraph }
            guard kind != item.kind else { return }
            item.kind = kind
            if kind == .branch {
                item.size = .zero
            } else if item.size.width < 1 || item.size.height < 1 {
                item.size = Idea(kind: kind, title: "").size
            }
        }
    }

    public mutating func reorder(_ id: IdeaID, to requestedIndex: Int) throws {
        let tree = try index()
        var siblings = tree.siblings(of: id)
        guard let from = siblings.firstIndex(of: id) else { throw MapError.missingIdea }
        let to = min(siblings.count - 1, max(0, requestedIndex))
        if from == to { return }
        siblings.remove(at: from)
        siblings.insert(id, at: to)
        number(siblings, using: tree.positions)
    }

    /// Reconnect a subtree without losing its idea identity or reusing a removed edge.
    public mutating func reparent(_ id: IdeaID, to parent: IdeaID?, at position: Int? = nil) throws {
        let tree = try index()
        guard let slot = tree.positions[id] else { throw MapError.missingIdea }
        guard parent != ideas[slot].parent else {
            if let position { try reorder(id, to: position) }
            return
        }
        guard ideas[slot].kind != .flow else { throw MapError.invalidGraph }
        var peers: [IdeaID]
        if let parent {
            guard let other = tree.positions[parent] else { throw MapError.missingIdea }
            guard !tree.descendants(of: [id]).contains(parent), ideas[other].kind != .flow else {
                throw MapError.invalidGraph
            }
            peers = tree.children[parent] ?? []
            ideas[other].collapsed = false
            if ideas[slot].parent == nil {
                ideas[slot].kind = .box
                ideas[slot].incomingID = UUID().uuidString
            }
        } else {
            peers = tree.roots
            ideas[slot].kind = .central
            ideas[slot].incomingID = nil
            if ideas[slot].size == .zero { ideas[slot].size = CGSize(width: 200, height: 80) }
        }
        number(tree.siblings(of: id).filter { $0 != id }, using: tree.positions)
        peers.insert(id, at: min(peers.count, max(0, position ?? peers.count)))
        number(peers, using: tree.positions)
        ideas[slot].parent = parent
        ideas[slot].sourcePoint = nil
        ideas[slot].targetPoint = nil
        ideas[slot].guides = []
    }

    @discardableResult
    public mutating func insert(
        _ placement: Insertion, at id: IdeaID, kind: IdeaKind = .branch,
        title: String = "", point: CGPoint? = nil
    ) throws -> IdeaID {
        guard let anchor = idea(id) else { throw MapError.missingIdea }
        guard (kind == .box || kind == .branch), anchor.kind != .flow else { throw MapError.invalidGraph }
        switch placement {
        case .child: return try add(to: id, kind: kind, title: title, at: point)
        case .preceding, .following:
            guard let parent = anchor.parent else { return try add(to: id, kind: kind, title: title, at: point) }
            let before = try index()
            let siblings = before.children[parent] ?? []
            let offset = siblings.firstIndex(of: id) ?? 0
            let target = offset + (placement == .preceding ? 0 : 1)
            let sign: CGFloat = placement == .preceding ? -1 : 1
            let y = anchor.position.y + sign * max(82, anchor.size.height + 30)
            let location = point ?? CGPoint(x: anchor.position.x, y: y)
            let new = try add(to: parent, kind: kind, title: title, at: location)
            try reorder(new, to: target)
            if point == nil {
                let close = siblings.filter { key in
                    guard let i = before.positions[key], key != id else { return false }
                    let item = ideas[i]
                    return abs(item.position.x - location.x) < 175
                        && sign * (item.position.y - anchor.position.y) > 0 && !item.pinned
                }
                if !close.isEmpty {
                    try translate(Set(close), by: CGSize(width: 0, height: y - anchor.position.y))
                }
            }
            return new
        case .above:
            guard let parent = anchor.parent, let node = idea(parent) else { throw MapError.invalidGraph }
            let peers = try index().siblings(of: id)
            let target = peers.firstIndex(of: id) ?? 0
            let new = try add(to: parent, kind: kind, title: title, at: point ?? anchor.position)
            try modify(new) { $0.style.ink = anchor.style.ink }
            try reorder(new, to: target)
            let dx: CGFloat = (anchor.position.x < node.position.x ? -1 : 1) * (kind == .box ? 260 : 175)
            if point == nil { try translate([id], by: CGSize(width: dx, height: 0)) }
            try reparent(id, to: new)
            return new
        case .below:
            let before = try index()
            let children = before.children[id] ?? []
            let new = try add(to: id, kind: kind, title: title, at: point)
            guard let first = children.first, let child = idea(first), let slot = ideas.indices.last else {
                return new
            }
            if point == nil {
                let dx = (child.position.x < anchor.position.x ? -1.0 : 1.0) * (kind == .box ? 260.0 : 175.0)
                ideas[slot].position = CGPoint(x: anchor.position.x + dx, y: anchor.position.y)
                try translate(Set(children), by: CGSize(width: dx, height: 0))
            }
            ideas[slot].order = 1
            for child in children {
                if let i = before.positions[child] {
                    ideas[i].parent = new
                    ideas[i].sourcePoint = nil
                    ideas[i].guides.removeAll()
                }
            }
            return new
        }
    }

    public mutating func swapLocations(_ a: IdeaID, _ b: IdeaID) throws {
        let tree = try index()
        guard let i = tree.positions[a], let j = tree.positions[b] else { throw MapError.missingIdea }
        let first = ideas[i], second = ideas[j]
        guard !first.pinned, !second.pinned, tree.topmost(in: [a, b]).count == 2 else {
            throw MapError.invalidGraph
        }
        let x = second.position.x - first.position.x, y = second.position.y - first.position.y
        try translate([a], by: CGSize(width: x, height: y))
        try translate([b], by: CGSize(width: -x, height: -y))
        if first.parent == second.parent {
            let swapped = tree.siblings(of: a).map { $0 == a ? b : ($0 == b ? a : $0) }
            number(swapped, using: tree.positions)
        }
    }

    public mutating func removePreservingChildren(_ ids: Set<IdeaID>) throws {
        let tree = try index()
        guard !ids.isEmpty, ids.allSatisfy({ tree.positions[$0] != nil }) else { throw MapError.missingIdea }
        guard ids.isDisjoint(with: tree.roots) else { throw MapError.lastRoot }
        // Propagate the nearest surviving parent once through the pre-order walk.
        var nearest = [IdeaID: IdeaID]()
        var newOrder = [IdeaID: [IdeaID]]()
        var changed = Set<IdeaID>()
        for id in tree.traversal {
            guard let prior = tree.parents[id], let slot = tree.positions[id] else { continue }
            let parent = nearest[prior] ?? prior
            if ids.contains(id) {
                nearest[id] = parent
                changed.insert(parent)
                continue
            }
            if parent != prior {
                ideas[slot].parent = parent
                ideas[slot].sourcePoint = nil
                ideas[slot].guides.removeAll()
            }
            newOrder[parent, default: []].append(id)
        }
        for key in changed { number(newOrder[key] ?? [], using: tree.positions) }
        discard(ids)
    }
}
