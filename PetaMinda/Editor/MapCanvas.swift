import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct CanvasBridge: NSViewRepresentable {
    let editor: EditorSession

    func makeNSView(context: Context) -> MapCanvas { MapCanvas(editor: editor) }
    func updateNSView(_ view: MapCanvas, context: Context) {
        view.updateTools(editor.tool, annotation: editor.annotation, picture: editor.pictureID)
        view.hitKeys = editor.find.visible ? editor.find.hits.map(\.id) : []
        view.indicators = MapIndicators(
            grid: editor.gridVisible, order: editor.showOrder, pins: editor.showPins, collapse: editor.showFolds)
        view.refresh(scene: editor.scene, camera: editor.camera, selection: editor.selection, draft: editor.draft)
    }
}

/// AppKit owns the responder chain and live tracking. Document mutations stay in EditorSession.
final class MapCanvas: NSView, NSTextFieldDelegate {
    let editor: EditorSession
    private var field: NSTextField?
    private var editingID: IdeaID?
    private var drag: Tracking?
    private var preview: MapScene?
    private var action: DirectGesture?
    var hitKeys = [IdeaID]()
    var indicators = MapIndicators(grid: false, order: false, pins: true, collapse: false)
    private var activeTool = CanvasTool.select
    private var activeAnnotation: MapAnnotation?
    private var activePicture: String?

    func updateTools(_ tool: CanvasTool, annotation: MapAnnotation?, picture: String?) {
        activePicture = picture
        if activeTool != tool {
            activeTool = tool
            window?.invalidateCursorRects(for: self)
        }
        activeAnnotation = annotation
        needsDisplay = true
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        if activeTool != .select {
            addCursorRect(visibleRect, cursor: .crosshair)
        }
    }
    func cancelTracking() { clearTracking() }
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
        clipsToBounds = true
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
            let details = current.content.indicators.map { $0.rawValue.capitalized }
            setAccessibilityHelp(
                details.isEmpty
                    ? "Use the Map menu to edit this idea."
                    : "Open the Content menu for " + details.joined(separator: ", ") + ".")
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
        cg.clip(to: bounds)
        cg.setFillColor(editor.scene?.paper ?? NSColor.white.cgColor)
        cg.fill(dirtyRect)
        guard let scene = preview ?? editor.scene else { return }
        if indicators.grid { drawGrid(in: cg, rect: dirtyRect) }
        scene.draw(in: cg, camera: editor.camera)
        if !hitKeys.isEmpty {
            cg.saveGState()
            cg.setStrokeColor(NSColor.systemOrange.cgColor)
            cg.setLineWidth(2.5)
            cg.setLineDash(phase: 0, lengths: [6, 3])
            for id in hitKeys {
                guard let area = scene.labelBounds[id] ?? scene.regions[id] else { continue }
                let rect = editor.camera.view(area).insetBy(dx: -3, dy: -3)
                guard rect.intersects(dirtyRect) else { continue }
                cg.addPath(CGPath(roundedRect: rect, cornerWidth: 6, cornerHeight: 6, transform: nil))
                cg.strokePath()
            }
            cg.restoreGState()
        }
        drawIndicators(in: cg, scene: scene, dirty: dirtyRect, options: indicators)
        guard editingID == nil else { return }
        if let activePicture, let area = scene.pictureBounds[activePicture] {
            let rect = editor.camera.view(area)
            cg.saveGState()
            cg.setLineWidth(1.5)
            cg.setStrokeColor(highlight.cgColor)
            cg.setFillColor(NSColor.white.cgColor)
            cg.stroke(rect)
            let grip = PictureGrip(
                area: rect, caption: scene.pictureCaptions[activePicture].map(editor.camera.view))
            cg.move(to: grip.start)
            cg.addLine(to: grip.end)
            cg.strokePath()
            let knob = CGRect(x: grip.end.x - 5, y: grip.end.y - 5, width: 10, height: 10)
            cg.fillEllipse(in: knob)
            cg.strokeEllipse(in: knob)
            let size = CGRect(x: rect.maxX - 5, y: rect.maxY - 5, width: 10, height: 10)
            cg.fill(size)
            cg.stroke(size)
            cg.restoreGState()
            return
        }
        drawToolOverlay(in: cg, scene: scene, gesture: action)
        if editor.annotation != nil || editor.tool == .reshape || action?.editing == true { return }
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
        if let target = hitFold(at: location) { editor.select(target); editor.fold(); return }
        let position = editor.camera.world(location)
        if editor.tool == .select, let detail = editor.scene?.detail(at: position) {
            editor.select(detail.owner)
            let tool: ContentTool =
                switch detail.kind {
                case .notes: .notes
                case .comments: .comments
                case .links, .attachments: .files
                case .audio: .audio
                case .tags: .tags
                }
            editor.showContent(tool)
            return
        }
        if event.clickCount == 2, editor.tool == .select, let image = editor.scene?.picture(at: position),
            let source = editor.displayFile.map.picture(image)
        {
            if source.sourceType == .sketch { editor.startSketch(source); return }
            if source.sourceType == .table || source.workbook != nil { editor.startTable(source); return }
        }
        let id = editor.scene?.hit(position, tolerance: 7 / editor.camera.scale)
        let extend = !event.modifierFlags.intersection([.shift, .command]).isEmpty
        if let tracking = directGesture(at: position, hit: id, extend: extend) {
            action = tracking
            needsDisplay = true
            return
        }
        if !extend, let picked = editor.scene?.hitAnnotation(at: position, tolerance: 5 / editor.camera.scale),
            id == nil || editor.scene?.annotationLabels[picked.id]?.contains(position) == true
        {
            editor.inspect(picked)
            needsDisplay = true
            return
        }
        if let id {
            if editor.pictureID != nil || extend || !editor.selection.contains(id) {
                editor.select(id, extending: extend)
            }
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
        if var current = action {
            guard current.revision == editor.document.revision else { clearTracking(); return }
            do {
                try current.update(local(event), editor: editor)
                action = current
                preview = current.preview
                needsDisplay = true
            } catch {
                clearTracking()
                editor.issue = error.localizedDescription
            }
            return
        }
        guard var tracking = drag else { return }
        let point = local(event)
        if tracking.moving {
            let dx = point.x - tracking.start.x, dy = point.y - tracking.start.y
            if delta == .zero && hypot(dx, dy) < 3 { return }
            let scale = tracking.camera.scale
            delta = editor.snapped(CGSize(width: dx / scale, height: dy / scale))
            var moved = editor.document.file
            do {
                try moved.map.translate(Set(editor.selection), by: delta)
                preview = try MapScene(editor.projected(moved))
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
        if var action {
            guard action.revision == editor.document.revision else { return }
            do {
                try action.update(local(event), editor: editor)
                action.finish(editor)
            } catch { editor.issue = error.localizedDescription }
            return
        }
        guard let drag, drag.revision == editor.document.revision, drag.moving, delta != .zero else { return }
        editor.move(by: delta)
    }

    private func clearTracking() {
        drag = nil
        action = nil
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

    override func selectAll(_ sender: Any?) { editor.select(.all) }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) {
            super.keyDown(with: event)
            return
        }
        if editor.pictureID != nil {
            let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
            switch event.keyCode {
            case 123...126:
                let delta = CGSize(
                    width: event.keyCode == 123 ? -step : event.keyCode == 124 ? step : 0,
                    height: event.keyCode == 125 ? step : event.keyCode == 126 ? -step : 0)
                editor.adjustPicture("Move Picture") { $0.move(by: delta) }
            case 49, 36, 76: editor.inspector = true
            case 51, 117: editor.delete()
            case 53: if action != nil { clearTracking() } else { editor.pictureID = nil }
            default: super.keyDown(with: event)
            }
            return
        }
        if event.modifierFlags.contains(.option), [123, 124, 125, 126].contains(event.keyCode) {
            let direction: EditorSession.Direction =
                switch event.keyCode {
                case 123: .left
                case 124: .right
                case 125: .down
                default: .up
                }
            editor.nudge(direction, by: event.modifierFlags.contains(.shift) ? 10 : 1)
            return
        }
        switch event.keyCode {
        case 123: editor.navigate(.left, extending: event.modifierFlags.contains(.shift))
        case 124: editor.navigate(.right, extending: event.modifierFlags.contains(.shift))
        case 125: editor.navigate(.down, extending: event.modifierFlags.contains(.shift))
        case 126: editor.navigate(.up, extending: event.modifierFlags.contains(.shift))
        case 48: editor.insert(kind: event.modifierFlags.contains(.option) ? .box : .branch)
        case 36, 76: editor.insert(event.modifierFlags.contains(.shift) ? .preceding : .following)
        case 49: editor.rename()
        case 51, 117: editor.delete()
        case 53:
            if drag != nil || action != nil {
                clearTracking()
            } else if editor.tool != .select {
                editor.useTool(.select)
            } else if editor.annotation != nil {
                editor.annotation = nil
            } else if editor.focusID != nil {
                editor.showMap()
            } else {
                editor.select(nil)
            }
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
}
