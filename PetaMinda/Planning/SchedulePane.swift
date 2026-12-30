import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct ScheduleDrag {
    let id: IdeaID
    let scene: ScheduleScene
    let action: BarAction
    let origin: CGPoint
    let revision: Int
    func updated(dx: CGFloat, snap: Int) throws -> PlanItem {
        try scene.layout.edit(id, action: action, by: dx, snap: snap)
    }
}

enum PlanConnection { case dependency, relationship }

@MainActor protocol ScheduleSurfaceOwner: AnyObject {
    func takeFocus()
    func reveal(_ id: IdeaID)
}

@Observable final class SchedulePane {
    let mode: ScheduleMode
    var workspace: Workspace { mode == .time ? .time : .project }
    var scene: ScheduleScene?
    private(set) var scale: CGFloat = 1
    private(set) var viewport: CGFloat = 700
    var error: String?
    var showChart = true
    var columns: Set<PlanColumn> = [.title, .progress, .start, .finish, .duration]
    var linking: PlanConnection?
    var from: IdeaID?
    var snap = 0
    var preferredTableWidth: CGFloat?
    @ObservationIgnored weak var surface: (any ScheduleSurfaceOwner)?

    init(_ mode: ScheduleMode) { self.mode = mode }

    func update(_ map: MindMap) {
        do {
            let width = min(2_000_000, max(120, (viewport * scale).rounded()))
            let drawing = try ScheduleScene(map, mode: mode, width: width, fallback: .local())
            if let from, drawing.layout.bars[from] == nil { cancelLink() }
            scene = drawing
            error = nil
        } catch {
            scene = nil
            self.error = error.localizedDescription
        }
    }
    func resize(_ width: CGFloat) {
        guard width.isFinite, width > 0 else { return }
        let next = max(120, width.rounded(.down))
        guard next != viewport else { return }
        viewport = next
        if let scene { update(scene.map) }
    }
    func zoom(_ factor: CGFloat) {
        guard factor.isFinite, factor > 0 else { return }
        scale = min(256, max(1, scale * factor))
        if let scene { update(scene.map) }
    }
    func fit() {
        scale = 1
        if let scene { update(scene.map) }
    }
    func reveal(_ id: IdeaID) { surface?.reveal(id) }
    func cancelLink() { linking = nil; from = nil }
    func discard() { scene = nil; cancelLink() }

    var dragSnap: Int {
        guard snap == 0, let axis = scene?.layout.axis else { return max(1, snap) }
        let seconds = Double(axis.span) / max(1, axis.width - 48)
        return [86400, 3600, 900, 60, 1].first { Double($0) >= seconds * 0.65 && Double($0) <= seconds * 8 }
            ?? (seconds < 1 ? 1 : seconds > 10800 ? 86400 : 60)
    }
}

extension EditorSession {
    var activeSchedule: SchedulePane? { spaces.schedule(spaces.active) }

    func applyDrag(_ drag: ScheduleDrag, to task: PlanItem) {
        guard document.revision == drag.revision, draft == nil, plan == nil else { return }
        let name = drag.action == .move ? "Move Task" : "Resize Task"
        edit(name) { try $0.map.schedule(task, on: drag.id) }
        activeSchedule?.reveal(drag.id)
    }

    func selectPlanned(_ id: IdeaID, in pane: SchedulePane, extending: Bool = false, reveal: Bool = false) {
        activate(pane.workspace)
        if let linking = pane.linking, pane.scene?.layout.bars[id] != nil {
            guard let source = pane.from else { pane.from = id; select(id); return }
            guard source != id else { pane.cancelLink(); return }
            pane.cancelLink()
            switch linking {
            case .dependency: edit("Add Dependency") { try $0.map.addDependency(from: source, to: id) }
            case .relationship: edit("Connect Ideas") { try $0.map.connect(source, to: id) }
            }
        }
        select(id, extending: extending, reveal: reveal)
    }

    func navigatePlanning(_ direction: Direction, in pane: SchedulePane, extending: Bool = false) {
        guard let scene = pane.scene else { return }
        let layout = scene.layout
        var target: IdeaID?
        if pane.mode == .gantt {
            let steps = layout.rows
            if let id = primary, let index = scene.rowPositions[id] {
                switch direction {
                case .up: target = steps[max(0, index - 1)].id
                case .down: target = steps[min(steps.count - 1, index + 1)].id
                case .left:
                    if canFold, current?.collapsed == false { fold(); return }
                    target = layout.index.parents[id]
                case .right:
                    if canFold, current?.collapsed == true { fold(); return }
                    target = layout.index.children[id]?.first
                }
            } else {
                target = steps.first?.id
            }
        } else if let key = primary, let bar = layout.bars[key] {
            let origin = bar.frame.center
            var best = CGFloat.infinity
            for (id, item) in layout.bars where id != key {
                let dx = item.frame.midX - origin.x, dy = item.frame.midY - origin.y
                let along: CGFloat =
                    switch direction {
                    case .right: dx;
                    case .left: -dx;
                    case .up: -dy;
                    case .down: dy
                    }
                guard along > 0 else { continue }
                let across = direction == .right || direction == .left ? abs(dy) : abs(dx)
                let score = along + across * 1.9
                if score < best || (score == best && id < (target ?? id)) { best = score; target = id }
            }
            if target == nil, let i = layout.order.firstIndex(of: key) {
                let next = i + ((direction == .right || direction == .down) ? 1 : -1)
                if layout.order.indices.contains(next) { target = layout.order[next] }
            }
        } else {
            target = layout.order.first
        }
        if let target { selectPlanned(target, in: pane, extending: extending, reveal: true) }
    }
}
