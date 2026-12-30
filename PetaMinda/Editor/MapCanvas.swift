import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct CanvasBridge: NSViewRepresentable {
    let editor: EditorSession

    func makeNSView(context: Context) -> MapCanvas { MapCanvas(editor: editor) }
    func updateNSView(_ view: MapCanvas, context: Context) {
        view.refresh(scene: editor.scene, camera: editor.camera, selection: editor.selection, draft: editor.draft)
    }
}

/// AppKit owns the responder chain and live tracking. Document mutations stay in EditorSession.
final class MapCanvas: NSView, NSTextFieldDelegate {
    private let editor: EditorSession
    private var field: NSTextField?
    private var editingID: IdeaID?
    private var drag: Tracking?
    private var preview: MapScene?
    private var delta = CGSize.zero
    private var keyboardFocus = false
    private var highlight = NSColor.controlAccentColor

    private struct Tracking {
        let start: CGPoint
        let camera: Camera
        let revision: Int
        let moving: Bool
        var last: CGPoint
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { true }

    init(editor: EditorSession) {
        self.editor = editor
        super.init(frame: .zero)
        editor.canvas = self
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("Mind map")
        setAccessibilityIdentifier("map-canvas")
        setAccessibilityHelp("Use the arrow keys to select an idea. Press Space to edit or Tab to add a child.")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        Task { @MainActor [weak self] in
            guard let self, let window, !(window.firstResponder is NSTextView) else { return }
            window.makeFirstResponder(self)
        }
    }

    func focus() { window?.makeFirstResponder(self) }

    override func becomeFirstResponder() -> Bool {
        keyboardFocus = true
        needsDisplay = true
        return true
    }

    override func resignFirstResponder() -> Bool {
        keyboardFocus = false
        needsDisplay = true
        return true
    }

    func refresh(scene: MapScene?, camera: Camera, selection: [IdeaID], draft: EditorSession.Draft?) {
        needsDisplay = true
        if let current = editor.current {
            setAccessibilityValue(current.title.isEmpty ? "Untitled idea" : current.title)
        } else {
            setAccessibilityValue("No selection")
        }
        if let draft, let frame = scene?.regions[draft.id] {
            if editingID != draft.id { startField(draft, frame: camera.view(frame)) }
            positionField(at: camera.view(frame))
        } else if field != nil {
            removeField()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        cg.setFillColor(editor.scene?.paper ?? NSColor.white.cgColor)
        cg.fill(dirtyRect)
        guard let scene = preview ?? editor.scene else { return }
        scene.draw(in: cg, camera: editor.camera)
        guard editingID == nil else { return }
        for id in editor.selection {
            guard let bounds = scene.regions[id] else { continue }
            let frame = editor.camera.view(bounds).insetBy(dx: -6, dy: -6)
            let line = CGPath(roundedRect: frame, cornerWidth: 9, cornerHeight: 9, transform: nil)
            cg.setLineWidth(4)
            cg.setStrokeColor(NSColor.white.withAlphaComponent(0.85).cgColor)
            cg.addPath(line)
            cg.strokePath()
            cg.setLineWidth(
                keyboardFocus || NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 2 : 1.5)
            cg.setStrokeColor(highlight.cgColor)
            cg.addPath(line)
            cg.strokePath()
            if id == editor.primary {
                for x in [frame.minX, frame.maxX] {
                    cg.setFillColor(NSColor.white.cgColor)
                    let dot = CGRect(x: x - 3.5, y: frame.midY - 3.5, width: 7, height: 7)
                    cg.fillEllipse(in: dot)
                    cg.strokeEllipse(in: dot)
                }
            }
        }
    }

    private func local(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }

    override func mouseDown(with event: NSEvent) {
        focus()
        let location = local(event)
        let position = editor.camera.world(location)
        let id = editor.scene?.hit(position, tolerance: 7 / editor.camera.scale)
        let extend = !event.modifierFlags.intersection([.shift, .command]).isEmpty
        if let id {
            if extend || !editor.selection.contains(id) { editor.select(id, extending: extend) }
            if event.clickCount == 2 {
                editor.select(id)
                editor.rename()
                return
            }
        } else if !extend {
            editor.select(nil)
        }
        drag = Tracking(
            start: location, camera: editor.camera, revision: editor.document.revision,
            moving: id != nil && editor.hasSelection && !event.modifierFlags.contains(.option), last: location)
    }

    override func mouseDragged(with event: NSEvent) {
        guard var tracking = drag else { return }
        let point = local(event)
        if tracking.moving {
            let dx = point.x - tracking.start.x, dy = point.y - tracking.start.y
            if delta == .zero && hypot(dx, dy) < 3 { return }
            let scale = tracking.camera.scale
            delta = CGSize(width: dx / scale, height: dy / scale)
            var moved = editor.document.file
            do {
                try moved.map.translate(Set(editor.selection), by: delta)
                preview = try MapScene(moved)
                needsDisplay = true
            } catch {
                clearTracking()
                editor.issue = error.localizedDescription
                return
            }
        } else {
            NSCursor.closedHand.set()
            editor.pan(CGSize(width: point.x - tracking.last.x, height: point.y - tracking.last.y))
        }
        tracking.last = point
        drag = tracking
    }

    override func mouseUp(with event: NSEvent) {
        defer { clearTracking() }
        guard let drag, drag.revision == editor.document.revision, drag.moving, delta != .zero else { return }
        editor.move(by: delta)
    }

    private func clearTracking() {
        drag = nil
        preview = nil
        delta = .zero
        needsDisplay = true
        NSCursor.arrow.set()
    }

    override func scrollWheel(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            editor.zoom(exp(event.scrollingDeltaY * 0.01), around: local(event))
        } else {
            let step: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 16
            editor.pan(CGSize(width: event.scrollingDeltaX * step, height: event.scrollingDeltaY * step))
        }
    }

    override func magnify(with event: NSEvent) {
        editor.zoom(1 + event.magnification, around: local(event))
    }

    override func smartMagnify(with event: NSEvent) {
        if editor.fitting { editor.zoom(2, around: local(event)) } else { editor.fit() }
    }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) {
            super.keyDown(with: event)
            return
        }
        switch event.keyCode {
        case 123: editor.navigate(.left)
        case 124: editor.navigate(.right)
        case 125: editor.navigate(.down)
        case 126: editor.navigate(.up)
        case 48: editor.insert(kind: event.modifierFlags.contains(.option) ? .box : .branch)
        case 36, 76: editor.insert(peer: true)
        case 49: editor.rename()
        case 51, 117: editor.delete()
        case 53:
            if drag != nil { clearTracking() } else { editor.select(nil) }
        default:
            if let characters = event.characters, !characters.isEmpty,
                characters.rangeOfCharacter(from: .controlCharacters) == nil,
                event.specialKey == nil, editor.hasSelection
            {
                editor.rename(startingWith: characters)
            } else {
                super.keyDown(with: event)
            }
        }
    }

    private func startField(_ draft: EditorSession.Draft, frame: CGRect) {
        if editingID == draft.id { return }
        removeField()
        let input = NSTextField(string: draft.initialText)
        input.placeholderString = "Idea"
        input.font = .systemFont(
            ofSize: min(27, max(15, (editor.current?.style.fontSize ?? 17) * editor.camera.scale)),
            weight: editor.current?.style.bold == true ? .semibold : .regular)
        input.bezelStyle = .roundedBezel
        input.alignment = .center
        input.lineBreakMode = .byTruncatingTail
        input.isEditable = true
        input.isSelectable = true
        input.delegate = self
        input.setAccessibilityLabel("Idea title")
        input.setAccessibilityIdentifier("edit-title")
        editingID = draft.id
        field = input
        addSubview(input)
        positionField(at: frame)
        // Enter editing after the SwiftUI focus update has finished. Selecting twice
        // causes AppKit to end the first field editor session synchronously.
        Task { @MainActor [weak self, weak input] in
            guard let self, let input, field === input else { return }
            input.selectText(nil)
            if draft.replacesText {
                let end = (input.stringValue as NSString).length
                input.currentEditor()?.selectedRange = NSRange(location: end, length: 0)
            }
        }
    }

    private func positionField(at area: CGRect) {
        guard let field else { return }
        let width = min(
            max(area.width + 14, 210, field.intrinsicContentSize.width + 55), max(100, bounds.width - 28))
        let height = max(30, field.intrinsicContentSize.height)
        let x = min(max(14, area.midX - width / 2), bounds.width - width - 14)
        let y = min(max(12, area.midY - height / 2), bounds.height - height - 12)
        field.frame = CGRect(x: x, y: y, width: width, height: height).integral
    }

    private func removeField() {
        editingID = nil
        field?.delegate = nil
        field?.removeFromSuperview()
        field = nil
    }

    func controlTextDidChange(_ obj: Notification) {
        if let editingID, let area = editor.scene?.regions[editingID] {
            positionField(at: editor.camera.view(area))
        }
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard let field else { return }
        let text = field.stringValue
        removeField()
        editor.commit(text)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        switch commandSelector {
        case #selector(NSResponder.cancelOperation(_:)):
            removeField()
            editor.cancel()
            focus()
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)):
            let value = textView.string
            removeField()
            editor.commit(value)
            focus()
            if commandSelector == #selector(NSResponder.insertTab(_:)) { editor.insert() }
        default: return false
        }
        return true
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let id = editor.scene?.hit(editor.camera.world(local(event)), tolerance: 7 / editor.camera.scale)
        else {
            return nil
        }
        focus()
        if !editor.selection.contains(id) { editor.select(id) }
        let menu = NSMenu()
        menu.autoenablesItems = false
        func item(_ name: String, _ selector: Selector, _ enabled: Bool = true) {
            let option = menu.addItem(withTitle: name, action: selector, keyEquivalent: "")
            option.target = self
            option.isEnabled = enabled
        }
        item("Edit Idea", #selector(editText))
        item("Add Branch", #selector(addChild))
        item("Add Box", #selector(addBox))
        if editor.canFold {
            item(editor.current?.collapsed == true ? "Expand" : "Collapse", #selector(toggleFold))
        }
        menu.addItem(.separator())
        item("Show Inspector", #selector(showInspector))
        item("Delete", #selector(removeIdea), editor.canDelete)
        return menu
    }

    @objc private func editText() { editor.rename() }
    @objc private func addChild() { editor.insert() }
    @objc private func addBox() { editor.insert(kind: .box) }
    @objc private func toggleFold() { editor.fold() }
    @objc private func removeIdea() { editor.delete() }
    @objc private func showInspector() { editor.inspector = true }
}
