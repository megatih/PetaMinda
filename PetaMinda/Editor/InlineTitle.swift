import AppKit
import MindaCore
import MindaGeometry

/// Let each canvas host the same AppKit field editor. Only the active pane
/// receives the draft, even though all panes preview its contents.
final class InlineTitle: NSObject, NSTextFieldDelegate {
    private weak var host: NSView?
    private let editor: EditorSession
    private var field: NSTextField?
    private weak var fieldEditor: NSTextView?
    private var originalChecks: NSTextCheckingTypes = 0
    private var editingID: IdeaID?
    private var target = CGRect.null
    private var scale: CGFloat = 1
    var editing: Bool { editingID != nil }

    init(in host: NSView, editor: EditorSession) {
        self.host = host
        self.editor = editor
    }

    func refresh(_ draft: EditorSession.Draft?, in area: CGRect?, scale: CGFloat) {
        self.scale = scale
        guard let draft, let area else {
            if field != nil { removeField() }
            return
        }
        target = area
        if editingID != draft.id { startField(draft, frame: area) }
        positionField(at: area)
    }

    private func focus() {
        if let host { host.window?.makeFirstResponder(host) }
    }

    /// Key-initiated entry synchronously hands the first event to AppKit so
    /// the field owns the entire input sequence, including dead keys and IME.
    func type(_ event: NSEvent, in area: CGRect, scale: CGFloat) {
        guard let draft = editor.draft else { return }
        self.scale = scale
        target = area
        startField(draft, frame: area, event: event)
    }

    private func startField(_ draft: EditorSession.Draft, frame: CGRect, event: NSEvent? = nil) {
        if editingID == draft.id { return }
        removeField()
        let input = NSTextField(string: draft.initialText)
        input.placeholderString = draft.capture ? "New child idea" : "Idea"
        input.font = .systemFont(
            ofSize: min(27, max(15, (editor.current?.style.fontSize ?? 17) * scale)),
            weight: editor.current?.style.bold == true ? .semibold : .regular)
        input.bezelStyle = .roundedBezel
        input.alignment = .center
        input.lineBreakMode = .byTruncatingTail
        input.isEditable = true
        input.isSelectable = true
        input.delegate = self
        input.setAccessibilityLabel(String(localized: "Idea title"))
        input.setAccessibilityIdentifier("edit-title")
        editingID = draft.id
        field = input
        host?.addSubview(input)
        positionField(at: frame)
        if let event {
            if let view = beginEditing(input, draft: draft) {
                view.keyDown(with: event)
                return
            }
            input.stringValue = event.characters ?? ""
        }

        // Enter editing after the SwiftUI focus update has finished. Selecting twice
        // causes AppKit to end the first field editor session synchronously.
        Task { @MainActor [weak self, weak input] in
            guard let self, let input, field === input else { return }
            _ = beginEditing(input, draft: draft)
        }
    }

    private func beginEditing(_ input: NSTextField, draft: EditorSession.Draft) -> NSTextView? {
        input.selectText(nil)
        guard let view = input.currentEditor() as? NSTextView else { return nil }
        let settings = Preferences.shared.value
        fieldEditor = view
        originalChecks = view.enabledTextCheckingTypes
        view.isContinuousSpellCheckingEnabled = settings.proofread
        view.isAutomaticSpellingCorrectionEnabled = settings.proofread && settings.correct
        if draft.replacesText {
            let end = (input.stringValue as NSString).length
            view.selectedRange = NSRange(location: end, length: 0)
        }
        return view
    }

    private func positionField(at area: CGRect) {
        guard let field, let bounds = host?.bounds else { return }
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
        // The value has already been collected or canceled. Avoid running
        // pending data detectors synchronously as the editor resigns, then
        // restore the shared editor for the next field in this window.
        fieldEditor?.enabledTextCheckingTypes = 0
        field?.removeFromSuperview()
        fieldEditor?.enabledTextCheckingTypes = originalChecks
        fieldEditor = nil
        field = nil
    }

    func controlTextDidChange(_ obj: Notification) {
        if editing { positionField(at: target) }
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
            if commandSelector == #selector(NSResponder.insertTab(_:)), NSApp.isFullKeyboardAccessEnabled {
                // Let AppKit finish editing and traverse the window's key view loop.
                return false
            }
            let value = textView.string
            removeField()
            editor.commit(value, addingChild: commandSelector == #selector(NSResponder.insertTab(_:)))
            focus()
        default: return false
        }
        return true
    }
}
