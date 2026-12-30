import AppKit
import MindaCore
import MindaGeometry
import MindaRender

struct DiagramConnection {
    let repeated: Bool
    var origin: IdeaID?
}

struct ConnectionPress {
    let idea: IdeaID
    let point: CGPoint
    let revision: Int
}

enum BubbleDirection: String, CaseIterable {
    case left = "Left", upLeft = "Upper Left", up = "Up", upRight = "Upper Right"
    case right = "Right", downRight = "Lower Right", down = "Down", downLeft = "Lower Left"

    var vector: CGSize {
        switch self {
        case .left: CGSize(width: -1, height: 0)
        case .upLeft: CGSize(width: -1, height: -1)
        case .up: CGSize(width: 0, height: -1)
        case .upRight: CGSize(width: 1, height: -1)
        case .right: CGSize(width: 1, height: 0)
        case .downRight: CGSize(width: 1, height: 1)
        case .down: CGSize(width: 0, height: 1)
        case .downLeft: CGSize(width: -1, height: 1)
        }
    }
}

extension EditorSession {
    /// Spatial navigation is independent of the hierarchy. The nearest bubble
    /// in front of the selection wins, with a penalty for lateral distance.
    func navigateBubbles(_ direction: BubbleDirection, in pane: DiagramPane) {
        guard pane.kind == .web, let layout = pane.scene?.layout else { return }
        guard let primary, let origin = layout.nodes[primary]?.anchor else {
            select(layout.order.first, reveal: true)
            return
        }
        let delta = direction.vector
        var target: IdeaID?
        var best = CGFloat.infinity
        for id in layout.order where id != primary {
            guard let item = layout.nodes[id] else { continue }
            let x = item.anchor.x - origin.x, y = item.anchor.y - origin.y
            let ahead = x * delta.width + y * delta.height
            let cross = abs(x * delta.height - y * delta.width)
            guard ahead > 0, cross <= ahead else { continue }
            let cost = ahead + cross * 2
            if cost < best { target = id; best = cost }
        }
        if let target { select(target, reveal: true) }
    }

    /// Repeated drawings do not open the inspector between strokes.
    func connectDiagram(in pane: DiagramPane, to target: IdeaID?, from pressed: IdeaID? = nil) {
        guard let mode = pane.connection, activeDiagram === pane, draft == nil else { return }
        defer { pane.surface?.needsDisplay = true }
        guard let target, let layout = pane.scene?.layout, layout.nodes[target] != nil else {
            pane.connection = mode.repeated ? .init(repeated: true) : nil
            return
        }
        guard let first = pressed ?? mode.origin else {
            pane.connection?.origin = target
            select(target)
            return
        }
        pane.connection = mode.repeated ? .init(repeated: true) : nil
        guard first != target, layout.nodes[first] != nil else { return }
        guard !displayFile.map.connections.contains(where: { $0.from == first && $0.to == target }) else { return }
        if mode.repeated {
            if edit("Add Relationship", { try $0.map.connect(first, to: target) }) { select(target) }
        } else {
            connect(first, to: target)
        }
    }
}
