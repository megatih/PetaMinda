import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct SpatialBridge: NSViewRepresentable {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let editor: EditorSession
    func makeNSView(context: Context) -> SpatialCanvas { SpatialCanvas(editor: editor) }
    func updateNSView(_ view: SpatialCanvas, context: Context) {
        view.refresh(
            scene: editor.space.scene, lens: editor.space.lens, selected: editor.selection,
            draft: editor.spaceActive ? editor.draft : nil, smooth: Preferences.shared.smoothEdges,
            translucent: Preferences.shared.translucentLabels && !reduceTransparency && contrast != .increased)
    }
}

final class SpatialCanvas: WorkspaceSurface {
    override var targetPane: (EditorSession, Workspace)? { (editor, .spatial) }
    let editor: EditorSession
    var pane: SpatialPane { editor.space }
    private(set) var projection: SpaceFrame?
    private(set) var scene: SpaceScene?
    private var gpu: SpatialLayer?
    private let labels = SpatialLabelsLayer(frame: .zero)
    private lazy var titleEditor = InlineTitle(in: self, editor: editor)
    private var drag: SpatialDrag?
    private var turn: (from: CGPoint, view: Perspective, pan: Bool, fit: Bool)?
    override var acceptsFirstResponder: Bool { true }
    override var isFlipped: Bool { true }

    init(editor: EditorSession) {
        self.editor = editor
        super.init(frame: .zero)
        clipsToBounds = true
        wantsLayer = true
        pane.surface = self
        labels.wantsLayer = true
        labels.autoresizingMask = [.width, .height]
        labels.canvas = self
        labels.setAccessibilityElement(false)
        addSubview(labels)
        focusRingType = .exterior
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(String(localized: "3D Map"))
        setAccessibilityIdentifier("space-canvas")
        setAccessibilityHelp(
            String(
                localized:
                    "Arrows select ideas. Option and arrows rotate. Space edits a title. Shift-Command-B adds a child. Open the outline to navigate the hierarchy."
            )
        )
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        Task { @MainActor [weak self] in
            guard let self, let window, editor.spaceActive, editor.draft == nil,
                !(window.firstResponder is NSTextView)
            else { return }
            window.makeFirstResponder(self)
        }
    }
    override func becomeFirstResponder() -> Bool { editor.activate(.spatial); return true }
    override func resignFirstResponder() -> Bool { cancelGesture(); return true }
    func refresh(
        scene: SpaceScene?, lens: Perspective?, selected: [IdeaID], draft: EditorSession.Draft?,
        smooth: Bool = true, translucent: Bool = true
    ) {
        if let drag, drag.revision != editor.document.revision || drag.selection != selected { stopDrag() }
        if scene !== self.scene {
            self.scene = scene
            if let surface = scene?.surface {
                if gpu == nil {
                    let live = SpatialLayer(self, surface: surface)
                    addSubview(live, positioned: .below, relativeTo: labels)
                    gpu = live
                }
                gpu?.isHidden = false
                labels.alternative = false
            } else {
                useAlternative()
            }
        }
        gpu?.smoothing = smooth
        labels.translucent = translucent
        projection = lens.flatMap { scene?.project($0, selected: Set(selected)) }
        let title = editor.current.map { $0.title.isEmpty ? String(localized: "Untitled idea") : $0.title }
        publishSelection(title ?? String(localized: "No selection"))
        var area: CGRect?
        if let draft {
            area = projection?.labels.first { $0.key == draft.id }?.frame
            if area == nil {
                let p = scene?.layout.node(draft.id).flatMap { lens?.project($0.center)?.point } ?? bounds.center
                area = CGRect(center: p, size: CGSize(width: 160, height: 30))
            }
        }
        titleEditor.refresh(draft, in: area, scale: 1)
        gpu?.needsDisplay = true
        labels.needsDisplay = true
    }
    func useAlternative() {
        gpu?.isHidden = true
        labels.alternative = true
        labels.needsDisplay = true
    }

    private func location(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }
    override func mouseDown(with event: NSEvent) {
        pane.takeFocus()
        editor.activate(.spatial)
        guard let frame = projection, editor.draft == nil else { return }
        let start = location(event)
        let flags = event.modifierFlags
        if !flags.contains(.option), let id = frame.hit(start), let node = frame.layout.node(id) {
            if flags.contains(.command) { editor.select(id, extending: true); return }
            if !editor.selection.contains(id) || event.clickCount > 1 || !editor.ready { editor.select(id) }
            if event.clickCount > 1 { editor.rename(); return }
            drag = SpatialDrag(
                editor: editor, source: node, lens: frame.lens, start: start, raise: flags.contains(.shift))
        } else {
            if event.clickCount > 1 { pane.fit(); return }
            turn = (start, frame.lens, flags.contains(.option), pane.fitting)
        }
    }
    override func mouseDragged(with event: NSEvent) {
        let point = location(event)
        if let turn {
            let dx = point.x - turn.from.x, dy = point.y - turn.from.y
            guard hypot(dx, dy) > 2 else { return }
            if turn.pan {
                pane.setView(turn.view.panned(by: CGSize(width: dx, height: dy)))
            } else {
                pane.setView(turn.view.orbit.turned(yaw: Float(-dx * 0.36), elevation: Float(dy * 0.29)))
            }
            NSCursor.closedHand.set()
        } else if let drag {
            let offset = drag.delta(point)
            labels.moving = drag.selection.prefix(120).compactMap { key in
                guard let node = scene?.layout.node(key),
                    let a = drag.lens.project(node.center), let b = drag.lens.project(node.center + offset)
                else { return nil }
                return (a.point, b.point)
            }
        }
    }
    override func mouseUp(with event: NSEvent) {
        if turn != nil { mouseDragged(with: event) }
        let pending = drag
        stopDrag()
        pending?.finish(editor, at: location(event))
    }
    private func stopDrag() {
        drag = nil
        turn = nil
        labels.moving = []
        NSCursor.arrow.set()
        window?.invalidateCursorRects(for: self)
    }
    private func cancelGesture() {
        if let turn { pane.setView(turn.view.orbit, fit: turn.fit) }
        if turn != nil || drag != nil { stopDrag() }
    }
    override func cancelOperation(_ sender: Any?) { cancelGesture() }
    override func scrollWheel(with event: NSEvent) {
        guard editor.draft == nil, drag == nil else { return }
        editor.activate(.spatial)
        if event.hasPreciseScrollingDeltas && !event.modifierFlags.contains(.option) {
            pane.pan(CGSize(width: event.scrollingDeltaX, height: event.scrollingDeltaY))
        } else {
            pane.zoom(
                exp(max(-0.5, min(0.5, event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.01 : 0.11)))))
        }
    }
    override func magnify(with event: NSEvent) {
        guard editor.draft == nil, drag == nil else { return }
        editor.activate(.spatial)
        pane.zoom(1 + event.magnification)
    }
    override func rotate(with event: NSEvent) {
        guard editor.draft == nil, drag == nil else { return }
        editor.activate(.spatial)
        pane.turn(event.rotation, 0)
    }
    override func selectAll(_ sender: Any?) { editor.select(.all) }
    override func keyDown(with event: NSEvent) {
        if traverse(event) { return }
        guard editor.draft == nil, !event.modifierFlags.contains(.command) else {
            super.keyDown(with: event); return
        }
        let option = event.modifierFlags.contains(.option)
        let shift = event.modifierFlags.contains(.shift)
        switch event.keyCode {
        case 123...126:
            let direction: EditorSession.Direction =
                switch event.keyCode {
                case 123: .left
                case 124: .right
                case 125: .down
                default: .up
                }
            if option {
                let step: Float = shift ? 30 : 7.5
                pane.turn(
                    direction == .right ? step : direction == .left ? -step : 0,
                    direction == .up ? step : direction == .down ? -step : 0)
            } else {
                editor.navigateSpace(direction, extending: shift)
            }
        case 48, 36, 76: editor.insertFromCanvas(tab: event.keyCode == 48, modifiers: event.modifierFlags)
        case 49: editor.rename()
        case 51, 117: editor.delete()
        case 53:
            if drag != nil || turn != nil {
                cancelGesture()
            } else if editor.focusID != nil {
                editor.showMap(); pane.fit()
            } else {
                editor.select(nil)
            }
        case 115: pane.reset()
        default:
            if let text = event.characters, !text.isEmpty, text.rangeOfCharacter(from: .controlCharacters) == nil,
                event.specialKey == nil, editor.hasSelection
            {
                editor.rename(startingWith: text)
            } else {
                super.keyDown(with: event)
            }
        }
    }
}
