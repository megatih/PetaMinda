import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

extension EditorSession {
    var ready: Bool {
        hasCurrentRevision && hasSelection && draft == nil && annotation == nil && pictureID == nil
    }
    var canStructure: Bool { ready && current?.kind != .flow }
    var canSplice: Bool {
        guard ready, let roots = scene?.layout.index.roots else { return false }
        return Set(roots).isDisjoint(with: selection)
    }
    var canHide: Bool {
        guard ready, let index = scene?.layout.index else { return false }
        let selected = Set(selection)
        return index.roots.contains { !selected.contains($0) && scene?.regions[$0] != nil }
    }

    func insertFromCanvas(tab: Bool, modifiers: NSEvent.ModifierFlags) {
        let placement: Insertion = tab ? .child : (modifiers.contains(.shift) ? .preceding : .following)
        insert(placement, kind: modifiers.contains(.option) ? .box : .branch)
    }

    func select(_ scope: SelectionScope, extending: Bool = false) {
        guard draft == nil, let tree = scene?.layout.index else { return }
        let ids = tree.select(scope, from: selection)
        if ids.isEmpty && scope != .none && scope != .inverse { return }
        setSelection((extending ? selection : []) + ids, reveal: ids.count == 1)
    }

    func focusSelection() {
        guard ready, let primary else { return }
        focusID = primary
        redraw()
        select(primary)
        fit()
    }

    func showMap() {
        guard draft == nil, focusID != nil else { return }
        focusID = nil
        redraw()
        fit()
        focusActive()
    }

    func foldAll(to level: Int?) {
        edit(level == nil ? "Expand All" : "Collapse Branches", reflow: true) { try $0.map.fold(to: level) }
    }

    func pin(_ state: Bool, scope: PinScope = .selection) {
        let ids = Set(selection)
        edit(state ? "Pin Ideas" : "Unpin Ideas") { try $0.map.pin(ids, in: scope, state: state) }
    }

    func unpinAll() {
        edit("Unpin All") { file in
            for i in file.map.ideas.indices { file.map.ideas[i].pinned = false }
        }
    }
    func hideSelection() {
        guard canHide else { return }
        let ids = Set(selection)
        edit("Hide Branches", reflow: true) { try $0.map.setHidden(true, ids: ids) }
    }
    func showAll() {
        showMap()
        edit("Show All Ideas", reflow: true) { try $0.map.showAll() }
    }
    func convert(_ kind: IdeaKind) {
        let targets = selection
        edit(kind == .box ? "Convert to Box" : "Convert to Branch", reflow: true) { file in
            for id in targets { try file.map.convert(id, to: kind) }
        }
    }

    func deleteKeepingChildren() {
        guard canSplice else { return }
        let targets = Set(selection)
        edit("Delete and Keep Children", reflow: true) { try $0.map.removePreservingChildren(targets) }
    }

    var canSwap: Bool {
        guard selection.count == 2, ready, let tree = scene?.layout.index else { return false }
        return tree.topmost(in: Set(selection)).count == 2
            && selection.allSatisfy { document.file.map.idea($0)?.pinned == false }
    }

    func swap() {
        guard canSwap else { return }
        let targets = selection
        edit("Swap Locations") { try $0.map.swapLocations(targets[0], targets[1]) }
    }

    func reorder(_ step: Int) {
        guard selection.count == 1, let primary, let peers = scene?.layout.index.siblings(of: primary),
            let at = peers.firstIndex(of: primary), peers.indices.contains(at + step)
        else { return }
        edit("Reorder Branch", reflow: true) { try $0.map.reorder(primary, to: at + step) }
    }

    func indent(out: Bool) {
        guard selection.count == 1, let current, let parent = current.parent, let tree = scene?.layout.index else {
            return
        }
        if out {
            guard let ancestor = tree.parents[parent],
                let offset = tree.siblings(of: parent).firstIndex(of: parent)
            else { return }
            edit("Promote Idea", reflow: true) { try $0.map.reparent(current.id, to: ancestor, at: offset + 1) }
        } else {
            guard let prior = tree.select(.previous, from: [current.id]).first else { return }
            edit("Demote Idea", reflow: true) { try $0.map.reparent(current.id, to: prior) }
        }
    }

    private var selectedBranches: [IdeaID] {
        if selection.count == 1 { return selection }
        return scene?.layout.index.topmost(in: Set(selection)) ?? []
    }

    func canDetach(as kind: IdeaKind) -> Bool {
        guard ready, kind == .central || kind == .floating, let tree = scene?.layout.index else { return false }
        let map = document.file.map
        var changed = false
        for id in selectedBranches {
            guard let i = tree.positions[id], map.ideas.indices.contains(i) else { return false }
            let idea = map.ideas[i]
            guard idea.id == id, idea.kind != .flow, kind == .central || idea.imageKey == nil else { return false }
            if idea.kind != kind || idea.parent != nil { changed = true }
        }
        return changed
    }

    func detach(as kind: IdeaKind = .central) {
        guard canDetach(as: kind) else { return }
        let ids = selectedBranches
        showMap()
        let name = kind == .floating ? "Make Floating Text" : "Make Central Idea"
        if edit(
            name, reflow: true,
            { file in
                for id in ids {
                    try file.map.reparent(id, to: nil)
                    try file.map.convert(id, to: kind)
                }
            })
        {
            setSelection(ids, reveal: true)
        }
    }

    func attachToPrimary() {
        guard let primary, selection.count > 1 else { return }
        moveHere(Array(selection.dropLast()), to: primary)
    }

    /// Reparenting two adjacent peers can otherwise leave a vertical branch
    /// with a squeezed label. Preserve manual placements that already have room.
    static func clearParent(in map: inout MindMap, id: IdeaID) throws {
        guard !map.arrangement.automatic, let item = map.idea(id), !item.pinned,
            let parent = item.parent.flatMap({ map.idea($0) })
        else { return }
        let base = parent.parent.flatMap { map.idea($0) }?.position.x
        let side: CGFloat = (base.map { parent.position.x < $0 } ?? (item.position.x < parent.position.x)) ? -1 : 1
        let distance = (item.position.x - parent.position.x) * side
        let label = item.kind == .branch ? CGFloat(item.title.count) * item.style.fontSize * 0.72 + 40 : 0
        let reach = parent.size.width / 2 + item.size.width / 2 + max(154, min(1400, label))
        guard distance < reach else { return }
        try map.translate([id], by: CGSize(width: side * (reach - distance), height: 0))
    }

    @discardableResult
    func moveHere(_ targets: [IdeaID], to id: IdeaID) -> Bool {
        guard let tree = scene?.layout.index, !targets.isEmpty, !targets.contains(id),
            targets.allSatisfy({ tree.positions[$0] != nil })
        else { return false }
        let roots = tree.topmost(in: Set(targets))
        let success = edit("Move Branches", reflow: true) { file in
            for key in roots {
                try file.map.reparent(key, to: id)
                try Self.clearParent(in: &file.map, id: key)
            }
        }
        if success { setSelection(roots, reveal: true) }
        return success
    }
}
