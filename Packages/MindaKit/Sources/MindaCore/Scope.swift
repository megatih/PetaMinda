import Foundation

public enum SelectionScope: CaseIterable, Sendable {
    case all, none, inverse, parent, children, siblings, ancestors, descendants, branch
    case siblingsAndAncestors, siblingsAndDescendants, first, last, previous, next
    case sameLevel, previousLevel, nextLevel
}

public enum PinScope: Sendable { case selection, ancestry, subtree }

extension GraphIndex {
    public func select(_ scope: SelectionScope, from selection: [IdeaID]) -> [IdeaID] {
        let current = Set(selection)
        let chosen: Set<IdeaID>
        switch scope {
        case .all: return visible
        case .none: return []
        case .inverse: return visible.filter { !current.contains($0) }
        case .parent: chosen = Set(selection.compactMap { parents[$0] })
        case .children: chosen = Set(selection.flatMap { children[$0] ?? [] })
        case .ancestors: chosen = ancestors(of: current)
        case .descendants: chosen = descendants(of: current).subtracting(current)
        case .branch: chosen = descendants(of: current)
        case .siblings, .siblingsAndAncestors, .siblingsAndDescendants:
            let origins = Set(selection.compactMap { parents[$0] })
            var group = Set(origins.flatMap { children[$0] ?? [] })
            if !current.isDisjoint(with: roots) { group.formUnion(roots) }
            switch scope {
            case .siblingsAndAncestors: chosen = group.union(ancestors(of: group))
            case .siblingsAndDescendants: chosen = descendants(of: group)
            default: chosen = group
            }
        case .sameLevel, .previousLevel, .nextLevel:
            guard let primary = selection.last, let level = depth[primary] else { return [] }
            let target = level + (scope == .nextLevel ? 1 : (scope == .previousLevel ? -1 : 0))
            return visible.filter { depth[$0] == target }
        case .first, .last, .previous, .next:
            guard let primary = selection.last else { return [] }
            let shown = Set(visible)
            let peers = siblings(of: primary).filter(shown.contains)
            guard let offset = peers.firstIndex(of: primary) else { return [] }
            let index: Int =
                switch scope {
                case .first: 0
                case .last: peers.count - 1
                case .previous: offset - 1
                default: offset + 1
                }
            return peers.indices.contains(index) ? [peers[index]] : []
        }
        return visible.filter(chosen.contains)
    }
}

extension MindMap {
    public mutating func fold(to depth: Int?) throws {
        let tree = try index()
        for slot in ideas.indices {
            let id = ideas[slot].id
            ideas[slot].collapsed = depth.map { (tree.depth[id] ?? 0) >= $0 && tree.children[id] != nil } ?? false
        }
    }

    public mutating func setHidden(_ hidden: Bool, ids: Set<IdeaID>, includingChildren: Bool = false) throws {
        let tree = try index()
        guard !ids.isEmpty, ids.allSatisfy({ tree.positions[$0] != nil }) else { throw MapError.missingIdea }
        let changed = includingChildren ? tree.descendants(of: ids) : ids
        if hidden {
            guard
                tree.roots.contains(where: { root in
                    guard let i = tree.positions[root] else { return false }
                    return !changed.contains(root) && !ideas[i].isHidden
                })
            else { throw MapError.lastRoot }
        } else {
            for i in tree.ancestors(of: changed).compactMap({ tree.positions[$0] }) {
                ideas[i].collapsed = false
                ideas[i].isHidden = false
            }
        }
        for i in changed.compactMap({ tree.positions[$0] }) { ideas[i].isHidden = hidden }
    }

    public mutating func showAll() throws {
        try fold(to: nil)
        for slot in ideas.indices where ideas[slot].isHidden { ideas[slot].isHidden = false }
    }

    public mutating func pin(_ ids: Set<IdeaID>, in scope: PinScope, state: Bool) throws {
        let tree = try index()
        guard !ids.isEmpty, ids.allSatisfy({ tree.positions[$0] != nil }) else { throw MapError.missingIdea }
        let targets =
            switch scope {
            case .selection: ids
            case .ancestry: ids.union(tree.ancestors(of: ids))
            case .subtree: tree.descendants(of: ids)
            }
        for i in targets.compactMap({ tree.positions[$0] }) { ideas[i].pinned = state }
    }
}

extension MapFile {
    /// A display-only projection. The editor always edits the complete document.
    public func focused(on id: IdeaID?) throws -> MapFile {
        guard let id else { return self }
        let index = try map.index()
        guard index.visible.contains(id) else { throw MapError.missingIdea }
        let included = index.descendants(of: [id]).union(index.ancestors(of: [id]))
        var result = self
        for i in map.ideas.indices where !included.contains(map.ideas[i].id) {
            result.map.ideas[i].isHidden = true
        }
        result.map.pictures.removeAll { $0.owner == nil }
        return result
    }
}
