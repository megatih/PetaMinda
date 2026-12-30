import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import UniformTypeIdentifiers

extension EditorSession {
    func newCard(_ kind: BoardCard, small: Bool = false) {
        if !hasSelection { select(scene?.layout.index.roots.first) }
        insert(card: kind, small: small)
    }

    func setDiagramOptions(_ name: String, change: (inout DiagramOptions) -> Void) {
        edit(name) { change(&$0.map.diagrams) }
    }

    func changeCards(_ name: String, change: (inout IdeaDiagram) -> Void) {
        guard ready else { return }
        let targets = Set(selection)
        edit(name) { try $0.map.applyDiagram(targets, change: change) }
    }

    func setImportance(_ weight: CGFloat) {
        guard weight.isFinite else { return }
        changeCards("Change Importance") { $0.importance = min(10, max(0.1, weight)) }
    }

    func moveDiagram(by delta: CGSize, in pane: DiagramPane) {
        guard ready, delta != .zero, let tree = pane.scene?.layout.index else { return }
        let targets = Set(selection)
        switch pane.kind {
        case .brainstorm:
            let ids = Set(tree.topmost(in: targets))
            edit("Move Cards") { file in
                try file.map.applyDiagram(ids) { $0.boardOffset += delta }
            }
        case .web: changeCards("Move Bubbles") { $0.webOffset += delta }
        default: break
        }
    }

    var canSwapCards: Bool {
        guard ready, selection.count == 2, let layout = activeDiagram?.scene?.layout,
            layout.kind == .brainstorm, selection.allSatisfy({ layout.nodes[$0] != nil })
        else { return false }
        return layout.index.topmost(in: Set(selection)).count == 2
    }

    func swapCards() {
        guard canSwapCards, let layout = activeDiagram?.scene?.layout,
            let a = layout.nodes[selection[0]], let b = layout.nodes[selection[1]]
        else { return }
        edit("Swap Cards") { file in
            try file.map.applyDiagram([a.id]) {
                $0.boardOffset += CGSize(width: b.center.x - a.center.x, height: b.center.y - a.center.y)
            }
            try file.map.applyDiagram([b.id]) {
                $0.boardOffset += CGSize(width: a.center.x - b.center.x, height: a.center.y - b.center.y)
            }
        }
    }

    func resetPlacement(_ kind: DiagramKind) {
        edit(kind == .radial ? "Reset Importance" : "Reset Positions") { try $0.map.resetDiagramPositions(kind) }
        spaces.visible.first { $0.kind == kind }?.fit()
    }

    func dropDiagram(_ id: IdeaID, on destination: IdeaID, in pane: DiagramPane, reparent: Bool) {
        guard draft == nil, id != destination, let layout = pane.scene?.layout,
            layout.nodes[id] != nil, layout.nodes[destination] != nil
        else { return }
        let tree = layout.index
        if reparent {
            let targets = selection.contains(id) ? selection : [id]
            guard !tree.descendants(of: Set(targets)).contains(destination) else { return }
            let roots = tree.topmost(in: Set(targets))
            guard
                edit(
                    "Move Ideas", reflow: true,
                    { file in
                        for key in roots {
                            try file.map.reparent(key, to: destination)
                            try Self.clearParent(in: &file.map, id: key)
                        }
                        if pane.kind == .web || pane.kind == .brainstorm {
                            try file.map.applyDiagram(Set(roots)) {
                                if pane.kind == .web { $0.webOffset = .zero } else { $0.boardOffset = .zero }
                            }
                        }
                    })
            else { return }
            setSelection(roots, reveal: true)
        } else if let index = tree.siblings(of: id).firstIndex(of: destination) {
            edit("Reorder Ideas", reflow: true) { try $0.map.reorder(id, to: index) }
            select(id, reveal: true)
        }
    }

    func expandGroup(_ id: IdeaID, in pane: DiagramPane) {
        guard pane.kind == .groups, displayFile.map.idea(id)?.collapsed == true else { return }
        edit("Expand Group", reflow: true) { try $0.map.modify(id) { $0.collapsed = false } }
        pane.reveal(id)
    }

    func choosePaperImage(_ kind: DiagramKind) {
        Task {
            do {
                guard let url = await LocalFiles.choose("Set Background", types: [.image]).first else { return }
                let bytes = try await LocalFiles.read(url)
                guard MapImage.decode(bytes) != nil else { throw LocalIssue.invalidMedia }
                edit("Change Background") { try $0.setDiagramBackdrop(bytes, for: kind) }
            } catch is CancellationError {} catch { issue = error.localizedDescription }
        }
    }

    func navigateDiagram(_ direction: Direction, in pane: DiagramPane, extending: Bool = false) {
        guard let layout = pane.scene?.layout else { return }
        guard let primary, let node = layout.nodes[primary] else {
            select(layout.order.first, reveal: true)
            return
        }
        let tree = layout.index
        let peers = tree.siblings(of: primary).filter { layout.nodes[$0] != nil }
        var target: IdeaID?
        switch pane.kind {
        case .groups, .web, .radial:
            switch direction {
            case .left: target = tree.parents[primary]
            case .right: target = tree.children[primary]?.first { layout.nodes[$0] != nil }
            case .up, .down:
                if let index = peers.firstIndex(of: primary), peers.count > 1 {
                    target = peers[(index + peers.count + (direction == .up ? -1 : 1)) % peers.count]
                }
            }
        case .organization, .brainstorm:
            let dx: CGFloat = direction == .right ? 1 : direction == .left ? -1 : 0
            let dy: CGFloat = direction == .down ? 1 : direction == .up ? -1 : 0
            var score = CGFloat.infinity
            for id in layout.order where id != primary {
                guard let item = layout.nodes[id] else { continue }
                let x = item.anchor.x - node.anchor.x, y = item.anchor.y - node.anchor.y
                guard x * dx + y * dy > 1 else { continue }
                let distance = hypot(x, y) + 2.25 * abs(x * dy - y * dx)
                if distance < score { target = id; score = distance }
            }
        }
        if let target {
            if layout.nodes[target] == nil {
                focusDiagram(on: target, in: pane)
            } else {
                select(target, extending: extending, reveal: true)
            }
        }
    }
}

extension CGSize {
    fileprivate static func += (value: inout CGSize, offset: CGSize) {
        value.width += offset.width
        value.height += offset.height
    }
}
