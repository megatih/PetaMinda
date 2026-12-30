import Foundation
import MindaCore
import MindaGeometry
import MindaRender

nonisolated struct IdeaTransfer: Codable {
    let window: UUID
    let revision: Int
    let ids: [IdeaID]
}

extension EditorSession {
    func transfer(_ id: IdeaID) -> IdeaTransfer {
        IdeaTransfer(
            window: dragSessionID, revision: document.revision, ids: selection.contains(id) ? selection : [id])
    }

    func allowedTransfer(_ items: [IdeaTransfer], onto target: IdeaID) -> [IdeaID]? {
        guard !items.isEmpty, items.allSatisfy({ $0.window == dragSessionID && $0.revision == document.revision }),
            draft == nil, let tree = scene?.layout.index, let index = tree.positions[target],
            displayFile.map.ideas[index].kind != .flow
        else { return nil }
        let ids = Set(items.flatMap(\.ids))
        guard !ids.isEmpty, !tree.descendants(of: ids).contains(target), scene?.regions[target] != nil,
            ids.allSatisfy({ id in tree.positions[id].map { displayFile.map.ideas[$0].kind != .flow } == true })
        else { return nil }
        return tree.topmost(in: ids)
    }

    @discardableResult
    func accept(_ items: [IdeaTransfer], on target: IdeaID, at index: Int? = nil) -> Bool {
        guard let roots = allowedTransfer(items, onto: target) else { return false }
        guard let index, let tree = scene?.layout.index else { return moveHere(roots, to: target) }
        let old = tree.children[target] ?? []
        let set = Set(roots)
        let offset = max(0, min(index, old.count))
        let desired = old.prefix(offset).filter { !set.contains($0) }.count
        let success = edit("Reorder Branches", reflow: true) { file in
            // Append first, then insert the moved group as a block in its original order.
            for key in roots {
                try file.map.reparent(key, to: target, at: file.map.ideas.count)
                if tree.parents[key] != target { try Self.clearParent(in: &file.map, id: key) }
            }
            for (distance, key) in roots.enumerated() { try file.map.reorder(key, to: desired + distance) }
        }
        if success { setSelection(roots, reveal: true) }
        return success
    }
}
