import AppKit
import MindaCore
import MindaGeometry
import MindaRender

final class ScheduleChart: WorkspaceSurface {
    override var targetPane: (EditorSession, Workspace)? { (editor, pane.workspace) }
    private let editor: EditorSession
    private let pane: SchedulePane
    private var drag: ScheduleDrag?
    private var preview: PlanItem?
    private var scene: ScheduleScene?
    private var chosen = Set<IdeaID>()
    private var connecting = false
    private var track: NSTrackingArea?
    private var hover: IdeaID?
    private var insertion: ScheduleTime?
    private var container: IdeaID?
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(editor: EditorSession, pane: SchedulePane) {
        self.editor = editor
        self.pane = pane
        super.init(frame: .zero)
        clipsToBounds = true
        focusRingType = .exterior
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(
            pane.mode == .gantt ? String(localized: "Gantt chart") : String(localized: "Time Map"))
        setAccessibilityIdentifier(pane.workspace.rawValue + "-canvas")
        setAccessibilityHelp(
            String(
                localized:
                    "Use the arrows to select a task, Space to edit and Option with Left or Right to shift by a day."
            ))
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func becomeFirstResponder() -> Bool {
        editor.activate(pane.workspace)
        needsDisplay = true
        return true
    }
    override func resignFirstResponder() -> Bool { cancelTracking(); return true }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
    func refresh(scene: ScheduleScene?, selection: Set<IdeaID>, connecting: Bool) {
        if let drag,
            drag.revision != editor.document.revision || !selection.contains(drag.id)
                || scene?.layout.axis.width != drag.scene.layout.axis.width
        {
            cancelTracking()
        }
        self.scene = scene
        self.chosen = selection
        self.connecting = connecting
        if let scene, let primary = editor.primary {
            publishSelection(scene.description(of: primary))
        } else {
            publishSelection(String(localized: "No selection"))
        }
        updateHint(hover)
        needsDisplay = true
        window?.invalidateCursorRects(for: self)
    }
    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let contrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.clip(to: dirtyRect)
        guard let scene else { NSColor.textBackgroundColor.setFill(); dirtyRect.fill(); return }
        scene.drawChart(in: cg, selection: chosen, dark: dark, contrast: contrast, stickyX: visibleRect.minX)
        guard let drag, let preview, let bar = scene.layout.bars[drag.id] else { return }
        let axis = scene.layout.axis
        let x = axis.x(preview.start)
        let end = axis.x(preview.finish)
        let ghost = CGRect(
            x: x - (bar.kind == .milestone ? 8 : 0), y: bar.frame.midY - 12, width: max(16, end - x), height: 24)
        NSColor.controlAccentColor.withAlphaComponent(0.24).setFill()
        NSColor.controlAccentColor.setStroke()
        let outline = NSBezierPath(roundedRect: ghost, xRadius: 5, yRadius: 5)
        outline.lineWidth = 2
        outline.fill()
        outline.stroke()
        let text = preview.start.stamp + (preview.kind == .milestone ? "" : "   –   " + preview.finish.stamp)
        let string = NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
                .foregroundColor: NSColor.labelColor,
            ])
        let size = string.size()
        let visible = visibleRect.insetBy(dx: 6, dy: 5)
        let width = min(visible.width, size.width + 16)
        let above = ghost.minY - size.height - 14
        let location = CGRect(
            x: max(visible.minX, min(visible.maxX - width, ghost.midX - width / 2)),
            y: above > visible.minY ? above : ghost.maxY + 4, width: width, height: size.height + 10)
        NSColor.windowBackgroundColor.setFill()
        NSBezierPath(roundedRect: location, xRadius: 5, yRadius: 5).fill()
        string.draw(in: location.insetBy(dx: 8, dy: 5))
    }
    override func resetCursorRects() {
        guard let scene else { return }
        if connecting { addCursorRect(visibleRect, cursor: .crosshair); return }
        for id in scene.layout.bars(intersecting: visibleRect) {
            guard let bar = scene.layout.bars[id] else { continue }
            addCursorRect(bar.pickFrame, cursor: .openHand)
            if bar.kind == .task, bar.frame.width >= 14 {
                for x in [bar.frame.minX, bar.frame.maxX] {
                    addCursorRect(
                        CGRect(x: x - 5, y: bar.frame.minY, width: 10, height: bar.frame.height),
                        cursor: .resizeLeftRight)
                }
            }
        }
    }
    override func updateTrackingAreas() {
        if let track { removeTrackingArea(track) }
        let tracking = NSTrackingArea(
            rect: .zero, options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self)
        addTrackingArea(tracking)
        track = tracking
        super.updateTrackingAreas()
    }
    private func id(at point: CGPoint) -> IdeaID? {
        guard let scene else { return nil }
        if let target = scene.layout.hit(point) { return target }
        if pane.mode == .time { return scene.layout.lanes.first { $0.heading.contains(point) }?.id }
        guard let row = Int(exactly: floor(point.y / ScheduleLayout.rowHeight)),
            scene.layout.rows.indices.contains(row)
        else { return nil }
        return scene.layout.rows[row].id
    }
    private func local(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }
    private func updateHint(_ id: IdeaID?) {
        hover = id
        toolTip = scene?.map.scheduleOptions.hints == true ? id.flatMap { scene?.description(of: $0) } : nil
    }
    override func mouseMoved(with event: NSEvent) {
        let next = id(at: local(event))
        if next != hover { updateHint(next) }
    }
    override func mouseExited(with event: NSEvent) { updateHint(nil) }

    override func mouseDown(with event: NSEvent) {
        guard editor.draft == nil, editor.plan == nil, let scene else { return }
        window?.makeFirstResponder(self)
        editor.activate(pane.workspace)
        cancelTracking()
        let point = local(event)
        let extending = !event.modifierFlags.intersection([.command, .shift]).isEmpty
        guard let target = id(at: point) else {
            pane.cancelLink()
            if event.clickCount == 2 {
                let lane = scene.layout.lanes.first { $0.frame.contains(point) }?.id
                editor.newPlan(
                    .task, at: try? scene.layout.axis.time(at: point.x),
                    under: lane ?? scene.layout.index.roots.first)
            } else if !extending {
                editor.select(nil)
            }
            return
        }
        let linked = pane.linking != nil
        editor.selectPlanned(target, in: pane, extending: extending)
        if linked { return }
        if event.clickCount == 2 { editor.openTask(); return }
        guard !extending, let bar = scene.layout.bars[target], bar.pickFrame.contains(point) else { return }
        drag = ScheduleDrag(
            id: target, scene: scene, action: bar.action(at: point), origin: point,
            revision: editor.document.revision)
    }

    private func update(_ event: NSEvent) {
        guard let drag, drag.revision == editor.document.revision else { cancelTracking(); return }
        let dx = local(event).x - drag.origin.x
        preview =
            abs(dx) < 2
            ? nil : try? drag.updated(dx: dx, snap: event.modifierFlags.contains(.option) ? 1 : pane.dragSnap)
        needsDisplay = true
    }
    override func mouseDragged(with event: NSEvent) {
        guard let drag else { return }
        if drag.action == .move { NSCursor.closedHand.set() }
        autoscroll(with: event)
        update(event)
    }
    override func mouseUp(with event: NSEvent) {
        update(event)
        let last = preview, source = drag
        cancelTracking()
        if let source, let last, last != source.scene.layout.bars[source.id]?.item {
            editor.applyDrag(source, to: last)
        }
    }
    private func cancelTracking() {
        if drag != nil { NSCursor.arrow.set() }
        drag = nil
        preview = nil
        needsDisplay = true
    }
    override func scrollWheel(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            pane.zoom(exp(event.scrollingDeltaY * 0.012))
        } else {
            super.scrollWheel(with: event)
        }
    }
    override func magnify(with event: NSEvent) { pane.zoom(1 + event.magnification) }
    override func smartMagnify(with event: NSEvent) { if pane.scale > 1 { pane.fit() } else { pane.zoom(2) } }
    override func selectAll(_ sender: Any?) { editor.setSelection(scene?.layout.order ?? []) }
    override func keyDown(with event: NSEvent) {
        if traverse(event) { return }
        guard event.modifierFlags.intersection([.command, .control]).isEmpty else {
            super.keyDown(with: event); return
        }
        let extending = event.modifierFlags.contains(.shift)
        switch event.keyCode {
        case 123...126:
            if event.modifierFlags.contains(.option), event.keyCode <= 124 {
                let step = extending ? 3600 : ScheduleTime.day
                editor.updateTasks("Move Tasks") { try $0.shift(event.keyCode == 123 ? -step : step) }
                editor.revealSelection()
            } else {
                let direction: EditorSession.Direction =
                    switch event.keyCode {
                    case 123: .left
                    case 124: .right
                    case 125: .down
                    default: .up
                    }
                editor.navigatePlanning(direction, in: pane, extending: extending)
            }
        case 36, 76, 49: if editor.hasSelection { editor.openTask() } else { editor.newPlan(.task) }
        case 51, 117: editor.unplan()
        case 53:
            if drag != nil {
                cancelTracking()
            } else if pane.linking != nil {
                pane.cancelLink()
            } else {
                editor.select(nil)
            }
        default: super.keyDown(with: event)
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let point = local(event)
        let menu = NSMenu()
        func item(_ name: String, _ selector: Selector) {
            menu.addItem(withTitle: name, action: selector, keyEquivalent: "").target = self
        }
        editor.activate(pane.workspace)
        if let id = id(at: point) {
            if !editor.selection.contains(id) { editor.select(id) }
            item("Task Details…", #selector(details))
            if editor.hasTaskSelection {
                item("Advance Completion", #selector(advance))
                item("Remove Schedule", #selector(removePlan))
            }
            menu.addItem(.separator())
        }
        insertion = try? scene?.layout.axis.time(at: point.x)
        container = scene?.layout.lanes.first { $0.frame.contains(point) }?.id
        item("Add Task Here…", #selector(newTask))
        item("Add Milestone Here…", #selector(newMilestone))
        item("Add Swimlane…", #selector(newLane))
        return menu
    }
    @objc private func details() { editor.openTask() }
    @objc private func advance() { editor.updateTasks("Advance Completion") { $0.advanceProgress() } }
    @objc private func removePlan() { editor.unplan() }
    @objc private func newTask() { editor.newPlan(.task, at: insertion, under: container) }
    @objc private func newMilestone() { editor.newPlan(.milestone, at: insertion, under: container) }
    @objc private func newLane() { editor.newPlan(.lane) }
}
