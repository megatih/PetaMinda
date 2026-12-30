import AppKit
import MindaCore
import MindaGeometry
import MindaRender

final class SlideSourceCanvas: WorkspaceSurface {
    let source: SlideSource
    private var camera = Camera()
    private var fitting = true
    private var drag: CGPoint?
    private var moved = false
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { true }
    init(_ source: SlideSource) {
        self.source = source
        super.init(frame: .zero)
        source.surface = self
        clipsToBounds = true
        focusRingType = .exterior
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityIdentifier("slide-source")
        setAccessibilityLabel(String(localized: "Map for slides"))
        setAccessibilityHelp(
            String(localized: "Select with the arrows. Hold Shift to add ideas or use the list to choose by name.")
        )
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    func update(_ ids: [IdeaID]) {
        publishSelection(ids.last.map { source.title($0) } ?? String(localized: "No selection"))
        needsDisplay = true
    }
    override func setFrameSize(_ newSize: NSSize) {
        let prior = bounds.center
        super.setFrameSize(newSize)
        if fitting { fit() } else { pan(from: prior, to: bounds.center) }
    }
    func fit() {
        fitting = true
        camera = Camera.fitted(to: source.scene.bounds, size: bounds.size, padding: 36)
        needsDisplay = true
    }
    func zoom(_ factor: CGFloat, around anchor: CGPoint? = nil) {
        guard factor.isFinite, factor > 0 else { return }
        camera.zoom(to: camera.scale * factor, around: anchor ?? bounds.center)
        fitting = false
        needsDisplay = true
    }
    private func pan(from: CGPoint, to: CGPoint) {
        camera.offset.x += to.x - from.x
        camera.offset.y += to.y - from.y
        fitting = false
        needsDisplay = true
    }
    private func region(_ id: IdeaID) -> CGRect? {
        (source.scene.labelBounds[id] ?? source.scene.regions[id]).map(camera.view)
    }
    func reveal() {
        if let key = source.ids.last, let frame = region(key), !bounds.insetBy(dx: 16, dy: 16).contains(frame) {
            pan(from: frame.center, to: bounds.center)
        }
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        cg.setFillColor(source.scene.paper)
        cg.fill(dirtyRect)
        source.scene.draw(in: cg, camera: camera)
        let accent = NSColor.controlAccentColor
        for (index, id) in source.ids.enumerated() {
            guard let region = region(id), region.insetBy(dx: -36, dy: -36).intersects(dirtyRect) else { continue }
            let box = region.insetBy(dx: -4, dy: -4)
            let border = NSBezierPath(roundedRect: box, xRadius: 6, yRadius: 6)
            NSColor.white.setStroke()
            border.lineWidth = 4
            border.stroke()
            accent.setStroke()
            border.lineWidth = 2
            border.stroke()
            let text = NSAttributedString(
                string: "\(index+1)",
                attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
                    .foregroundColor: NSColor.white,
                ])
            let size = text.size()
            let badge = CGRect(
                center: CGPoint(x: box.maxX, y: box.minY), size: CGSize(width: max(18, size.width + 9), height: 18)
            )
            let shape = NSBezierPath(roundedRect: badge, xRadius: 9, yRadius: 9)
            NSColor.black.setFill()
            shape.fill()
            NSColor.white.setStroke()
            shape.stroke()
            text.draw(at: CGRect(center: badge.center, size: size).origin)
        }
    }
    override func selectAll(_ sender: Any?) { source.choose(.all) }
    override func keyDown(with event: NSEvent) {
        if traverse(event) { return }
        guard (123...126).contains(event.keyCode), event.modifierFlags.intersection([.command, .control]).isEmpty
        else { super.keyDown(with: event); return }
        let keys: [EditorSession.Direction] = [.left, .right, .down, .up]
        source.move(keys[Int(event.keyCode) - 123], extending: event.modifierFlags.contains(.shift))
    }
    private func point(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        drag = point(event)
        moved = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let drag, moved || drag.distance(to: point(event)) > 3 else { return }
        let location = point(event)
        moved = true
        pan(from: drag, to: location)
        self.drag = location
    }
    override func mouseUp(with event: NSEvent) {
        defer { drag = nil }
        guard let drag, !moved else { return }
        let extend = !event.modifierFlags.intersection([.command, .shift]).isEmpty
        if let id = source.scene.hit(camera.world(drag), tolerance: 7 / camera.scale) {
            source.pick(id, extending: extend)
        } else if !extend {
            source.choose(.none)
        }
    }
    override func magnify(with event: NSEvent) { zoom(1 + event.magnification, around: point(event)) }
    override func smartMagnify(with event: NSEvent) { fit() }
    override func scrollWheel(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            zoom(exp(event.scrollingDeltaY * 0.01), around: point(event)); return
        }
        let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 16
        pan(from: .zero, to: CGPoint(x: event.scrollingDeltaX * scale, y: event.scrollingDeltaY * scale))
    }
}
