import AppKit
import MindaCore
import MindaRender
import SwiftUI

/// A preview owns no document state. Thumbnails use the very same drawing
/// path as the editable stage and the full-size audience window.
struct SlidePreview: NSViewRepresentable {
    let scene: SlideScene
    let frame: PresentationFrame
    var editor: EditorSession?
    var scale: CGFloat = 1
    var reducedMotion = false
    func makeNSView(context: Context) -> SlidePaper { SlidePaper(editor: editor) }
    func updateNSView(_ view: SlidePaper, context: Context) {
        view.update(scene: scene, frame: frame, scale: scale, reducedMotion: reducedMotion)
    }
}

final class SlidePaper: WorkspaceSurface {
    override var targetPane: (EditorSession, Workspace)? { editor.map { ($0, .presentation) } }
    private weak var editor: EditorSession?
    private var scene: SlideScene?
    private var current = PresentationFrame(index: 0)
    private var zoom: CGFloat = 1
    private var still = false
    private var start: CGPoint?
    private var shift = CGSize.zero
    override var acceptsFirstResponder: Bool { editor != nil }
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }

    init(editor: EditorSession?) {
        self.editor = editor
        super.init(frame: .zero)
        clipsToBounds = true
        if let editor {
            editor.presentation.surface = self
            focusRingType = .exterior
            setAccessibilityElement(true)
            setAccessibilityRole(.group)
            setAccessibilityLabel(String(localized: "Slide preview"))
            setAccessibilityHelp(
                String(localized: "Use the arrows to change slides. Drag to reframe. Press Return to edit notes."))
            setAccessibilityIdentifier("slide-preview")
        } else {
            setAccessibilityElement(false)
        }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { editor == nil ? nil : super.hitTest(point) }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, editor != nil else { return }
        Task { @MainActor [weak self] in
            guard let self, let window, let editor, editor.slidesActive, editor.draft == nil,
                !(window.firstResponder is NSTextView)
            else { return }
            window.makeFirstResponder(self)
        }
    }

    func update(scene: SlideScene, frame: PresentationFrame, scale: CGFloat, reducedMotion: Bool) {
        if self.scene?.renderID == scene.renderID, current.index == frame.index,
            current.previous == frame.previous, current.progress == frame.progress, zoom == scale,
            still == reducedMotion
        {
            return
        }
        if current.index != frame.index || self.scene?.deck.id != scene.deck.id || zoom != scale {
            cancelPan()
        }
        self.scene = scene
        current = frame
        zoom = scale
        still = reducedMotion
        if editor != nil {
            publishSelection(
                String(
                    localized: "\(frame.index+1) of \(scene.deck.slides.count), \(scene.title(at: frame.index))"))
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let scene, let cg = NSGraphicsContext.current?.cgContext, !bounds.isEmpty else { return }
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.clip(to: dirtyRect)
        cg.setFillColor(scene.drawing.paper)
        cg.fill(bounds)
        cg.translateBy(x: bounds.midX * (1 - zoom) + shift.width, y: bounds.midY * (1 - zoom) + shift.height)
        cg.scaleBy(x: zoom, y: zoom)
        do { try scene.draw(current, in: cg, size: bounds.size, reducedMotion: still) } catch {
            NSColor.secondaryLabelColor.setFill(); dirtyRect.fill()
        }
    }

    override func becomeFirstResponder() -> Bool {
        editor?.activate(.presentation)
        return true
    }
    override func resignFirstResponder() -> Bool { cancelPan(); return true }
    override func resetCursorRects() {
        super.resetCursorRects()
        if editor?.presentation.selected.isEmpty == false { addCursorRect(visibleRect, cursor: .openHand) }
    }
    override func mouseDown(with event: NSEvent) {
        guard let editor, editor.draft == nil else { return }
        window?.makeFirstResponder(self)
        if editor.presentation.selected.isEmpty { editor.jumpToSlide(current.index) }
        if event.clickCount == 2 { editor.inspector = true; editor.presentation.inspectingDeck = false; return }
        start = convert(event.locationInWindow, from: nil)
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let p = convert(event.locationInWindow, from: nil)
        shift = CGSize(width: p.x - start.x, height: p.y - start.y)
        NSCursor.closedHand.set()
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        guard start != nil, let editor, !bounds.isEmpty else { return }
        let delta = shift
        cancelPan()
        window?.invalidateCursorRects(for: self)
        guard hypot(delta.width, delta.height) > 2 else { return }
        let x = delta.width / (bounds.width * zoom)
        let y = delta.height / (bounds.height * zoom)
        editor.editSlides("Reframe Slides") { slide in
            slide.style.camera.offset.width = min(4, max(-4, slide.style.camera.offset.width + x))
            slide.style.camera.offset.height = min(4, max(-4, slide.style.camera.offset.height + y))
        }
    }
    private func cancelPan() {
        start = nil
        shift = .zero
        needsDisplay = true
    }
    override func cancelOperation(_ sender: Any?) { cancelPan() }
    override func magnify(with event: NSEvent) { editor?.presentation.zoom(1 + event.magnification) }
    override func selectAll(_ sender: Any?) { editor?.selectRelatedSlides(.all) }

    override func keyDown(with event: NSEvent) {
        if traverse(event) { return }
        guard let editor, editor.draft == nil, !event.modifierFlags.contains(.command) else {
            super.keyDown(with: event); return
        }
        let show = editor.presentation
        let extend = event.modifierFlags.contains(.shift)
        let option = event.modifierFlags.contains(.option)
        switch event.keyCode {
        case 123, 126, 116:
            if option, let first = show.indices.first, first > 0 {
                editor.moveSlides(to: first - 1)
            } else {
                editor.jumpToSlide(show.index - 1, extending: extend)
            }
        case 124, 125, 121:
            if option, let last = show.indices.last, last + 1 < show.count {
                editor.moveSlides(to: last + 2)
            } else {
                editor.jumpToSlide(show.index + 1, extending: extend)
            }
        case 115: editor.jumpToSlide(0, extending: extend)
        case 119: editor.jumpToSlide(show.count - 1, extending: extend)
        case 51, 117: editor.removeSlides()
        case 36, 76: if show.selected.count == 1 { show.dialog = .notes }
        case 53: cancelPan()
        default: super.keyDown(with: event)
        }
    }
}
