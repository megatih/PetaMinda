import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct DiagramBridge: NSViewRepresentable {
    let editor: EditorSession
    let pane: DiagramPane
    func makeNSView(context: Context) -> DiagramCanvas { DiagramCanvas(editor: editor, pane: pane) }
    func updateNSView(_ view: DiagramCanvas, context: Context) {
        view.refresh(
            scene: pane.scene, camera: pane.camera, selection: editor.selection,
            hits: editor.find.visible ? editor.find.hits.map(\.id) : [],
            draft: editor.activeDiagram === pane ? editor.draft : nil, connecting: pane.connecting)
    }
}

final class DiagramCanvas: WorkspaceSurface {
    override var targetPane: (EditorSession, Workspace)? { (editor, pane.workspace) }
    let editor: EditorSession
    let pane: DiagramPane
    private lazy var titleEditor = InlineTitle(in: self, editor: editor)
    private var drag: DiagramDrag?
    private var press: ConnectionPress?
    private var keyboardConnection = false
    private var over: IdeaID?
    private var hover: IdeaID?
    private var highlights = [IdeaID]()
    private var track: NSTrackingArea?
    private var lastPoint = CGPoint.zero
    private var showsConnector = false
    private var contrast: Bool { NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast }
    private var accent: NSColor { NSColor.controlAccentColor }
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(editor: EditorSession, pane: DiagramPane) {
        self.editor = editor
        self.pane = pane
        super.init(frame: .zero)
        clipsToBounds = true
        pane.surface = self
        focusRingType = .exterior
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(pane.workspace.name)
        setAccessibilityIdentifier(pane.kind.rawValue + "-canvas")
        setAccessibilityHelp(
            String(
                localized:
                    "Use arrow keys to select an idea, Space to edit and Shift-Command-B to add a child. The outline lists all ideas."
            ))
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        Task { @MainActor [weak self] in
            guard let self, let window, editor.activeDiagram === pane,
                editor.draft == nil, !(window.firstResponder is NSTextView)
            else { return }
            window.makeFirstResponder(self)
        }
    }

    override func becomeFirstResponder() -> Bool {
        editor.activate(pane.workspace)
        needsDisplay = true
        return true
    }
    override func resignFirstResponder() -> Bool {
        stopDragging()
        return true
    }

    override func updateTrackingAreas() {
        if let track { removeTrackingArea(track) }
        let item = NSTrackingArea(
            rect: .zero, options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self)
        addTrackingArea(item)
        track = item
        super.updateTrackingAreas()
    }
    override func resetCursorRects() {
        super.resetCursorRects()
        if showsConnector { addCursorRect(visibleRect, cursor: .crosshair) }
    }
    func refresh(
        scene: DiagramScene?, camera: Camera, selection: [IdeaID], hits: [IdeaID],
        draft: EditorSession.Draft?, connecting: Bool
    ) {
        if let drag, drag.revision != editor.document.revision || drag.selection != selection { stopDragging() }
        highlights = hits
        if connecting != showsConnector {
            press = nil
            keyboardConnection = true
            showsConnector = connecting
            window?.invalidateCursorRects(for: self)
        }
        if let idea = editor.current {
            publishSelection(idea.title.isEmpty ? String(localized: "Untitled idea") : idea.title)
        } else {
            publishSelection(String(localized: "No selection"))
        }
        let area = draft.flatMap { scene?.layout.nodes[$0.id]?.title }
        titleEditor.refresh(draft, in: area.map(camera.view), scale: camera.scale)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: bounds)
        let camera = pane.camera
        guard let scene = pane.scene else {
            context.setFillColor(NSColor.textBackgroundColor.cgColor)
            context.fill(dirtyRect)
            return
        }
        scene.draw(in: context, camera: camera, viewport: bounds)
        guard !titleEditor.editing else { return }
        context.translateBy(x: camera.offset.x, y: camera.offset.y)
        context.scaleBy(x: camera.scale, y: camera.scale)
        context.setLineJoin(.round)
        let unit = 1 / camera.scale
        let view = context.boundingBoxOfClipPath.insetBy(dx: -12 * unit, dy: -12 * unit)
        func mark(_ id: IdeaID?, color: NSColor, width: CGFloat, inner: Bool = false) {
            guard let id, let path = scene.shapes[id], path.boundingBox.intersects(view) else { return }
            if inner {
                context.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor)
                context.setLineWidth((width + 2) * unit)
                context.addPath(path)
                context.strokePath()
            }
            context.setStrokeColor(color.cgColor)
            context.setLineWidth(unit * width)
            context.addPath(path)
            context.strokePath()
        }
        if let hover, drag == nil { mark(hover, color: accent.withAlphaComponent(0.55), width: 2) }
        if !highlights.isEmpty {
            context.setLineDash(phase: 0, lengths: [6 * unit, 4 * unit])
            for id in highlights { mark(id, color: .systemOrange, width: 3) }
            context.setLineDash(phase: 0, lengths: [])
        }
        let focused = window?.firstResponder === self
        for id in editor.selection { mark(id, color: accent, width: focused || contrast ? 3 : 2, inner: true) }
        if case .connection(let key) = editor.annotation, let route = scene.relationships[key] {
            context.setStrokeColor(accent.cgColor)
            context.setLineWidth(3 * unit)
            context.addPath(route.path)
            context.strokePath()
        }
        if let mode = pane.connection, let key = mode.origin ?? press?.idea, let node = scene.layout.nodes[key] {
            mark(key, color: accent, width: 3.5, inner: true)
            let tip =
                keyboardConnection
                ? (editor.primary.flatMap { scene.layout.nodes[$0]?.anchor } ?? node.anchor)
                : camera.world(lastPoint)
            context.setStrokeColor(accent.cgColor)
            context.setLineWidth(2 * unit)
            context.setLineDash(phase: 0, lengths: [5 * unit, 3 * unit])
            context.move(to: node.anchor)
            context.addLine(to: tip)
            context.strokePath()
            context.setLineDash(phase: 0, lengths: [])
        }
        if let weight = currentWeight {
            let center = drag?.weight == nil ? weight.handle : camera.world(lastPoint)
            let rect = CGRect(center: center, size: CGSize(width: 12 * unit, height: 12 * unit))
            context.setFillColor(NSColor.white.cgColor)
            context.setStrokeColor(accent.cgColor)
            context.setLineWidth(2 * unit)
            context.fillEllipse(in: rect)
            context.strokeEllipse(in: rect)
            if drag?.weight != nil {
                context.move(to: weight.sector.origin)
                context.addLine(to: center)
                context.strokePath()
            }
        }
        guard let drag, drag.source != nil, drag.weight == nil else { return }
        if let over { mark(over, color: .systemGreen, width: 3.5, inner: true) }
        let delta = drag.delta(to: drag.current)
        context.translateBy(x: delta.width, y: delta.height)
        context.setLineDash(phase: 0, lengths: [5 * unit, 3 * unit])
        context.setFillColor(accent.withAlphaComponent(0.14).cgColor)
        let moving =
            pane.kind == .brainstorm
            ? scene.layout.index.descendants(of: Set(editor.selection)) : Set(editor.selection)
        for id in moving {
            guard let path = scene.shapes[id] else { continue }
            context.addPath(path)
            context.fillPath()
            mark(id, color: accent, width: 2)
        }
    }

    private var currentWeight: DiagramWeight? {
        guard pane.kind == .radial, let id = editor.primary else { return nil }
        return DiagramWeight(editor: editor, pane: pane, id: id)
    }

    private func location(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }

    override func mouseMoved(with event: NSEvent) {
        let point = location(event)
        lastPoint = point
        keyboardConnection = false
        let next = pane.scene?.layout.hit(pane.camera.world(point))
        if next != hover || pane.connecting { hover = next; needsDisplay = true }
    }
    override func mouseExited(with event: NSEvent) {
        hover = nil
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        pane.takeFocus()
        editor.activate(pane.workspace)
        guard let scene = pane.scene, editor.draft == nil else { return }
        let point = location(event)
        lastPoint = point
        let world = pane.camera.world(point)
        let extend = !event.modifierFlags.intersection([.command, .shift]).isEmpty
        if pane.connecting {
            keyboardConnection = false
            press = scene.layout.hit(world).map {
                ConnectionPress(idea: $0, point: point, revision: editor.document.revision)
            }
            if press == nil { editor.connectDiagram(in: pane, to: nil) }
            needsDisplay = true
            return
        }
        if let weight = currentWeight, point.distance(to: pane.camera.view(weight.handle)) <= 10 {
            drag = DiagramDrag(editor: editor, pane: pane, source: editor.primary, start: point, weight: weight)
            return
        }
        if let id = scene.disclosures.first(where: {
            pane.camera.view($0.value).insetBy(dx: -2, dy: -2).contains(point)
        })?.key {
            editor.select(id)
            editor.fold()
            return
        }
        let target = scene.layout.hit(world)
        if target == nil,
            let relation = scene.relationships.first(where: {
                $0.value.path.copy(
                    strokingWithWidth: 10 / pane.camera.scale, lineCap: .round, lineJoin: .round, miterLimit: 4
                ).contains(world)
            })
        {
            editor.inspect(.connection(relation.key))
            return
        }
        if let target {
            if !editor.selection.contains(target) || extend || editor.pictureID != nil || editor.annotation != nil
            {
                editor.select(target, extending: extend)
            }
            if event.clickCount == 2 {
                editor.select(target)
                editor.rename()
                return
            }
            if !extend, editor.displayFile.map.diagrams.autoExpand, pane.kind == .groups {
                editor.expandGroup(target, in: pane)
            }
            if !editor.selection.contains(target) { return }
        } else if !extend {
            editor.select(nil)
        }
        drag = DiagramDrag(editor: editor, pane: pane, source: target, start: point)
    }
    override func mouseDragged(with event: NSEvent) {
        if let press {
            guard press.revision == editor.document.revision, pane.connecting else { stopDragging(); return }
            if press.point.distance(to: location(event)) > 3 { pane.connection?.origin = press.idea }
            mouseMoved(with: event)
            return
        }
        guard var tracking = drag else { return }
        guard tracking.revision == editor.document.revision else { stopDragging(); return }
        let point = location(event)
        lastPoint = point
        if tracking.source == nil {
            pane.pan(CGSize(width: point.x - tracking.current.x, height: point.y - tracking.current.y))
            NSCursor.closedHand.set()
        } else if tracking.weight == nil
            && (tracking.attachment(pane, option: event.modifierFlags.contains(.option)) || pane.kind == .radial)
        {
            over = pane.scene?.layout.hit(pane.camera.world(point))
        } else {
            over = nil
        }
        tracking.current = point
        drag = tracking
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        defer { stopDragging() }
        if let press {
            guard press.revision == editor.document.revision, pane.connecting else { return }
            let point = location(event)
            let target = pane.scene?.layout.hit(pane.camera.world(point))
            let from = press.point.distance(to: point) > 3 ? press.idea : nil
            editor.connectDiagram(in: pane, to: target, from: from)
            return
        }
        drag?.finish(
            editor: editor, pane: pane, at: location(event), reparent: event.modifierFlags.contains(.option))
    }
    private func stopDragging() {
        if drag != nil { NSCursor.arrow.set() }
        drag = nil
        press = nil
        over = nil
        needsDisplay = true
    }

    override func scrollWheel(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            pane.zoom(exp(event.scrollingDeltaY * 0.01), around: location(event))
        } else {
            let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 16
            pane.pan(CGSize(width: event.scrollingDeltaX * scale, height: event.scrollingDeltaY * scale))
        }
    }
    override func magnify(with event: NSEvent) { pane.zoom(1 + event.magnification, around: location(event)) }
    override func smartMagnify(with event: NSEvent) {
        if pane.fitting { pane.zoom(2, around: location(event)) } else { pane.fit() }
    }
    override func selectAll(_ sender: Any?) { editor.setSelection(pane.scene?.layout.order ?? []) }
    override func keyDown(with event: NSEvent) {
        if traverse(event) { return }
        guard event.modifierFlags.intersection([.command, .control]).isEmpty else {
            super.keyDown(with: event); return
        }
        if pane.connecting {
            keyboardConnection = true
            switch event.keyCode {
            case 36, 76, 49:
                editor.connectDiagram(in: pane, to: editor.primary)
                return
            case 53: stopDragging(); pane.connection = nil; return
            case 123...126: break
            default: super.keyDown(with: event); return
            }
        }
        let extra = event.modifierFlags.contains(.shift)
        switch event.keyCode {
        case 123...126:
            let direction: EditorSession.Direction =
                switch event.keyCode {
                case 123: .left
                case 124: .right
                case 125: .down
                default: .up
                }
            if !pane.connecting && event.modifierFlags.contains(.option)
                && (pane.kind == .brainstorm || pane.kind == .web)
            {
                let step: CGFloat = extra ? 10 : 1
                editor.moveDiagram(
                    by: CGSize(
                        width: direction == .left ? -step : direction == .right ? step : 0,
                        height: direction == .up ? -step : direction == .down ? step : 0), in: pane)
            } else {
                editor.navigateDiagram(direction, in: pane, extending: extra)
            }
        case 48, 36, 76: editor.insertFromCanvas(tab: event.keyCode == 48, modifiers: event.modifierFlags)
        case 49: editor.rename()
        case 51, 117: editor.delete()
        case 53:
            if drag != nil {
                stopDragging()
            } else if pane.focus != nil {
                editor.focusDiagram(on: nil, in: pane)
            } else {
                editor.select(nil)
            }
        default:
            if let text = event.characters,
                (!text.isEmpty || (pane.kind == .web && event.charactersIgnoringModifiers?.isEmpty == false)),
                text.rangeOfCharacter(from: .controlCharacters) == nil,
                event.specialKey == nil, editor.hasSelection
            {
                if pane.kind == .web {
                    editor.captureBubble()
                    if let draft = editor.draft, draft.capture, let node = pane.scene?.layout.nodes[draft.id] {
                        titleEditor.type(event, in: pane.camera.view(node.title), scale: pane.camera.scale)
                    }
                } else {
                    editor.rename(startingWith: text)
                }
            } else {
                super.keyDown(with: event)
            }
        }
    }
}
