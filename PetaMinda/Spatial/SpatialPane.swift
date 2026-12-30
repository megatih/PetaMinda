import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

/// Camera gestures stay in this document window. Only Save Viewpoint
/// changes the opening view stored in the document.
@Observable final class SpatialPane {
    private(set) var scene: SpaceScene?
    private(set) var orbit = Orbit()
    private(set) var viewport = CGSize.zero
    private(set) var fitting = true
    private(set) var error: String?
    private var reference: Float = 850
    private var initialized = false
    var library = false
    @ObservationIgnored weak var surface: SpatialCanvas?

    var scale: CGFloat { CGFloat(reference / orbit.distance) }
    var lens: Perspective? { try? Perspective(orbit: orbit, size: viewport) }
    var locked: Bool { scene?.file.map.space.zoomLocked ?? false }
    func takeFocus() { if let surface { surface.window?.makeFirstResponder(surface) } }
    func discard() { scene = nil; library = false }
    func update(_ file: MapFile) {
        do {
            let view = try SpaceScene(file)
            scene = view
            error = nil
            if !initialized {
                initialized = true
                if let start = file.map.space.saved { orbit = start; fitting = false }
            }
            reframe()
        } catch { scene = nil; self.error = error.localizedDescription }
    }
    func resize(_ value: CGSize) {
        guard value != viewport, value.isMapSize, value.width > 0, value.height > 0 else { return }
        viewport = value
        reframe()
    }
    private func reframe() {
        guard let scene, let fitted = try? scene.layout.fitted(size: viewport, from: orbit).orbit else { return }
        reference = fitted.distance
        if fitting { orbit = fitted }
    }
    func fit(on ids: Set<IdeaID>? = nil) {
        guard let scene, let fitted = try? scene.layout.fitted(size: viewport, from: orbit, on: ids) else {
            return
        }
        fitting = ids?.isEmpty != false
        if fitting { reference = fitted.orbit.distance }
        orbit = fitted.orbit
    }
    func restore() {
        if let saved = scene?.file.map.space.saved { setView(saved) } else { reset() }
    }
    func reset() {
        orbit = Orbit()
        fitting = true
        reframe()
    }
    func setView(_ value: Orbit, fit: Bool = false) {
        guard value.valid else { return }
        fitting = fit
        orbit = value
    }
    func zoom(_ factor: CGFloat) {
        guard !locked, factor > 0, factor.isFinite else { return }
        setView(orbit.zoomed(by: Float(factor)))
    }
    func pan(_ delta: CGSize) {
        if let lens { setView(lens.panned(by: delta)) }
    }
    func turn(_ yaw: Float, _ elevation: Float) {
        setView(orbit.turned(yaw: yaw, elevation: elevation))
    }
    func reveal(_ key: IdeaID) {
        guard let lens, let node = scene?.layout.node(key) else { return }
        let area = CGRect(origin: .zero, size: viewport).insetBy(dx: 24, dy: 22)
        if let point = lens.project(node.center), area.contains(point.point) { return }
        var next = orbit
        next.target = node.center
        setView(next)
    }
}

extension EditorSession {
    var spaceActive: Bool { spaces.active == .spatial }
    func spaceOptions(_ name: String, change: (inout SpatialSettings) -> Void) {
        edit(name) { change(&$0.map.space) }
    }
    func saveOrbit(clear: Bool = false) {
        let current: Orbit? = clear ? nil : space.orbit
        spaceOptions(clear ? "Clear Viewpoint" : "Save Viewpoint") { $0.saved = current }
    }
    func chooseObject(_ model: SpatialObject?) {
        guard ready else { return }
        let ids = Set(selection)
        edit(model == nil ? "Remove Object" : "Choose Object") {
            try $0.map.setObject(model, on: ids)
            if model != nil { $0.map.space.showObjects = true }
        }
    }
    func adjustPose(_ name: String, change: (inout SpatialIdea) -> Void) {
        guard ready else { return }
        let ids = Set(selection)
        edit(name) { try $0.map.adjustSpatial(ids, change) }
    }
    func clearPose() { adjustPose("Reset 3D Placement") { $0 = SpatialIdea() } }
    func navigateSpace(_ direction: Direction, extending: Bool = false) {
        guard let scene = space.scene, let lens = space.lens else { return }
        guard let primary, let node = scene.layout.node(primary), let start = lens.project(node.center)?.point
        else {
            select(scene.layout.nodes.first?.key, reveal: true)
            return
        }
        let dx: CGFloat = direction == .right ? 1 : direction == .left ? -1 : 0
        let dy: CGFloat = direction == .down ? 1 : direction == .up ? -1 : 0
        var best: IdeaID?
        var distance = CGFloat.infinity
        for item in scene.layout.nodes where item.key != primary {
            guard let point = lens.project(item.center)?.point else { continue }
            let x = point.x - start.x, y = point.y - start.y
            guard dx * x + dy * y > 1 else { continue }
            let cost = hypot(x, y) + 1.9 * abs(dx * y - dy * x)
            if cost < distance { best = item.key; distance = cost }
        }
        if let best { select(best, extending: extending, reveal: true) }
    }
}

struct SpatialDrag {
    let lens: Perspective
    let source: SpaceNode
    let revision: Int
    let selection: [IdeaID]
    let start: CGPoint
    let raise: Bool
    init(editor: EditorSession, source: SpaceNode, lens: Perspective, start: CGPoint, raise: Bool) {
        self.lens = lens
        self.source = source
        self.start = start
        self.raise = raise
        self.revision = editor.document.revision
        self.selection = editor.selection
    }
    func delta(_ end: CGPoint) -> SIMD3<Float> {
        if raise {
            let factor = lens.project(source.center)?.scale ?? 1
            return SIMD3(0, Float((start.y - end.y) / max(0.0001, factor)), 0)
        }
        return lens.displacement(from: start, to: end, at: source.center.y) ?? .zero
    }
    func finish(_ editor: EditorSession, at end: CGPoint) {
        guard editor.spaceActive, editor.draft == nil, editor.document.revision == revision,
            editor.selection == selection, end.distance(to: start) > 2
        else { return }
        let shift = delta(end)
        guard shift != .zero else { return }
        editor.adjustPose("Move in 3D") { $0.offset += shift }
    }
}
