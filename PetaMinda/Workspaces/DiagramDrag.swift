import AppKit
import MindaCore
import MindaGeometry
import MindaRender

/// Drag the end of a sector to request a different share of its parent.
/// The other sectors retain their relative weights.
struct DiagramWeight {
    let sector: RingSector
    let remaining: CGFloat
    let parentExtent: CGFloat
    let handle: CGPoint

    init?(editor: EditorSession, pane: DiagramPane, id: IdeaID) {
        guard pane.kind == .radial, editor.selection == [id], let layout = pane.scene?.layout,
            let sector = layout.nodes[id]?.sector, let parent = layout.index.parents[id]
        else { return nil }
        let peers = layout.index.children[parent] ?? []
        let weights = peers.filter { $0 != id && layout.nodes[$0] != nil }
        guard !weights.isEmpty else { return nil }
        remaining = weights.reduce(CGFloat.zero) { sum, key in
            guard let slot = layout.index.positions[key] else { return sum }
            return sum + editor.presentedMap.ideas[slot].diagram.importance
        }
        self.sector = sector
        parentExtent = layout.nodes[parent]?.sector?.extent ?? 2 * .pi
        handle = sector.point(angle: sector.start + sector.extent)
    }

    func weight(at point: CGPoint) -> CGFloat {
        let angle = atan2(point.y - sector.origin.y, point.x - sector.origin.x)
        let move = angle - sector.start - sector.extent
        let change = atan2(sin(move), cos(move))
        let desired = min(parentExtent, max(0, sector.extent + change))
        return min(10, max(0.1, remaining * desired / max(0.0000001, parentExtent - desired)))
    }
}

/// Store the document revision and the immutable camera at mouse down.
/// Nothing enters undo history until the pointer is released.
struct DiagramDrag {
    let revision: Int
    let camera: Camera
    let start: CGPoint
    let source: IdeaID?
    let selection: [IdeaID]
    let weight: DiagramWeight?
    var current: CGPoint

    init(editor: EditorSession, pane: DiagramPane, source: IdeaID?, start: CGPoint, weight: DiagramWeight? = nil) {
        revision = editor.document.revision
        self.start = start
        self.source = source
        current = start
        selection = editor.selection
        self.weight = weight
        camera = pane.camera
    }

    func delta(to end: CGPoint) -> CGSize {
        CGSize(width: (end.x - start.x) / camera.scale, height: (end.y - start.y) / camera.scale)
    }

    func attachment(_ pane: DiagramPane, option: Bool) -> Bool {
        option || pane.kind == .organization || pane.kind == .groups
    }

    func finish(editor: EditorSession, pane: DiagramPane, at point: CGPoint, reparent: Bool) {
        guard let source, start.distance(to: point) > 3, editor.draft == nil, editor.document.revision == revision,
            editor.selection == selection, editor.activeDiagram === pane, pane.camera == camera
        else { return }
        let world = camera.world(point)
        if let weight {
            editor.setImportance(weight.weight(at: world))
        } else if attachment(pane, option: reparent) || pane.kind == .radial {
            if let key = pane.scene?.layout.hit(world) {
                editor.dropDiagram(source, on: key, in: pane, reparent: attachment(pane, option: reparent))
            }
        } else {
            editor.moveDiagram(by: delta(to: point), in: pane)
        }
    }
}
