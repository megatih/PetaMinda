import AppKit
import MindaCore
import MindaGeometry
import MindaRender

struct BranchShortcut {
    var fullAccess: Bool
    static var current: Self { Self(fullAccess: NSApp?.isFullKeyboardAccessEnabled == true) }
    var hint: String {
        fullAccess
            ? String(localized: "Add a child branch (Shift-Command-B)")
            : String(localized: "Add a child branch (Tab)")
    }
    var canvasHint: String {
        fullAccess
            ? String(localized: "Space to edit · ⇧⌘B to add a branch")
            : String(localized: "Space to edit · Tab to add a branch")
    }
}

/// Shared keyboard and accessibility behavior for the drawing surfaces.
/// The outline and tables still use their native AppKit/SwiftUI controls.
class WorkspaceSurface: NSView {
    var targetPane: (EditorSession, Workspace)? { nil }

    override func isAccessibilityEnabled() -> Bool {
        guard acceptsFirstResponder else { return false }
        guard let (editor, mode) = targetPane else { return true }
        return editor.hasCurrentRevision && editor.spaces.displayed.contains(mode)
    }

    override func accessibilityPerformPress() -> Bool {
        guard isAccessibilityEnabled(), targetPane?.0.draft == nil, let window else { return false }
        return window.makeFirstResponder(self)
    }

    override var focusRingMaskBounds: NSRect {
        let area = visibleRect
        guard acceptsFirstResponder, area.width > 8, area.height > 8 else { return .zero }
        return area.insetBy(dx: 3, dy: 3)
    }

    override func drawFocusRingMask() {
        let rect = focusRingMaskBounds
        if !rect.isEmpty { NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5).fill() }
    }

    /// Never consume app switching or the Option-Tab boxed branch shortcut.
    final func traverse(_ event: NSEvent, fullAccess: Bool = NSApp.isFullKeyboardAccessEnabled) -> Bool {
        let flags = event.modifierFlags
        guard event.keyCode == 48, flags.intersection([.command, .option]).isEmpty,
            fullAccess || flags.contains(.control), let window
        else { return false }
        if flags.contains(.shift) { window.selectPreviousKeyView(self) } else { window.selectNextKeyView(self) }
        return true
    }

    func publishSelection(_ value: String) {
        guard (accessibilityValue() as? String) != value else { return }
        setAccessibilityValue(value)
        if window != nil { NSAccessibility.post(element: self, notification: .valueChanged) }
    }

    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        guard let (editor, mode) = targetPane else { return nil }
        let snapshot = CanvasTarget(editor, in: mode)
        return editor.commands(in: mode).map { command in
            NSAccessibilityCustomAction(name: command.name) { [weak self] in
                guard let self, let (editor, pane) = self.targetPane, mode == pane,
                    snapshot == CanvasTarget(editor, in: pane), editor.commands(in: pane).contains(command)
                else { return false }
                return editor.perform(command, in: pane)
            }
        }
    }
}

/// Accessibility clients can keep an action after the user has navigated away.
/// Validate both the context and the requested operation again at execution.
private struct CanvasTarget: Equatable {
    let revision: Int
    let ideas: [IdeaID]
    let picture: String?
    let slide: UUID?

    init(_ editor: EditorSession, in mode: Workspace) {
        revision = editor.document.revision
        ideas = editor.selection
        picture = editor.pictureID
        slide = mode == .presentation ? editor.presentation.current?.id : nil
    }
}

private enum CanvasCommand: Equatable {
    case choose(String, IdeaID)
    case slide(Int)
    case edit, add, task, notes, fold(Bool), inspect, outline

    var name: String {
        switch self {
        case .choose(let name, _): name
        case .slide(let step): step > 0 ? String(localized: "Next Slide") : String(localized: "Previous Slide")
        case .edit: String(localized: "Edit Idea")
        case .add: String(localized: "Add Branch")
        case .task: String(localized: "Edit Task")
        case .notes: String(localized: "Edit Speaker Notes")
        case .fold(let collapsed):
            collapsed ? String(localized: "Expand Branch") : String(localized: "Collapse Branch")
        case .inspect: String(localized: "Show Inspector")
        case .outline: String(localized: "Show Outline")
        }
    }
}

extension EditorSession {
    private func visibleOrder(in mode: Workspace) -> [IdeaID] {
        switch mode {
        case .map: scene?.layout.index.visible ?? []
        case .spatial: space.scene?.layout.nodes.map(\.key) ?? []
        case .time, .project: spaces.schedule(mode)?.scene?.layout.order ?? []
        default: spaces.pane(mode)?.scene?.layout.order ?? []
        }
    }

    fileprivate func commands(in mode: Workspace) -> [CanvasCommand] {
        guard readyForDocumentActions, plan == nil, spaces.displayed.contains(mode),
            let tree = scene?.layout.index
        else { return [] }
        var actions = [CanvasCommand]()
        if mode == .presentation {
            let show = presentation
            guard show.revision == document.revision, show.current != nil, show.dialog == nil,
                show.stage == nil, show.source == nil
            else { return [] }
            if show.index > 0 { actions.append(.slide(-1)) }
            if show.index + 1 < show.count { actions.append(.slide(1)) }
            if show.selected.count == 1 { actions.append(.notes) }
            return actions
        }
        let order = visibleOrder(in: mode)
        let task = mode == .project || mode == .time
        if ready, let primary, let slot = order.firstIndex(of: primary) {
            if slot > 0 {
                actions.append(
                    .choose(
                        task ? String(localized: "Previous Task") : String(localized: "Previous Idea"),
                        order[slot - 1]))
            }
            if slot + 1 < order.count {
                actions.append(
                    .choose(
                        task ? String(localized: "Next Task") : String(localized: "Next Idea"), order[slot + 1]))
            }
            if task {
                actions.append(.task)
            } else {
                if let id = tree.parents[primary], order.contains(id) {
                    actions.append(.choose(String(localized: "Parent Idea"), id))
                }
                if let children = tree.children[primary], let id = children.first(where: order.contains) {
                    actions.append(.choose(String(localized: "First Child"), id))
                }
                actions.append(.edit)
                if canStructure { actions.append(.add) }
                if canFold, let current { actions.append(.fold(current.collapsed)) }
            }
        } else if let first = order.first {
            actions.append(
                .choose(task ? String(localized: "First Task") : String(localized: "First Idea"), first))
        }
        if (hasSelection || pictureID != nil || annotation != nil) && !inspector { actions.append(.inspect) }
        if !outlineVisible { actions.append(.outline) }
        return actions
    }

    fileprivate func perform(_ action: CanvasCommand, in mode: Workspace) -> Bool {
        activate(mode)
        guard spaces.active == mode else { return false }
        switch action {
        case .choose(_, let key): select(key, reveal: true); return primary == key
        case .edit: rename(); return draft != nil
        case .add: insert(); return draft != nil
        case .task: openTask(); return plan != nil
        case .slide(let step):
            let destination = presentation.index + step
            jumpToSlide(destination)
            return presentation.index == destination
        case .notes: presentation.dialog = .notes; return true
        case .fold(let before): fold(); return current?.collapsed == !before
        case .inspect: inspector = true; return true
        case .outline: toggleOutline(); return outlineVisible
        }
    }
}

extension SlideSourceCanvas {
    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        let order = source.scene.layout.index.visible
        let selection = source.ids
        var result = [NSAccessibilityCustomAction]()
        func offer(_ name: String, _ position: Int, extending: Bool = false) {
            guard order.indices.contains(position) else { return }
            let key = order[position]
            if extending && selection.contains(key) { return }
            result.append(
                NSAccessibilityCustomAction(name: name) { [weak self] in
                    guard let self, self.source.ids == selection, self.source.surface === self else {
                        return false
                    }
                    self.source.pick(key, extending: extending)
                    return self.source.ids.last == key
                })
        }
        if let selected = selection.last, let index = order.firstIndex(of: selected) {
            offer(String(localized: "Previous Idea"), index - 1)
            offer(String(localized: "Next Idea"), index + 1)
            offer(String(localized: "Add Next Idea"), index + 1, extending: true)
        } else {
            offer(String(localized: "First Idea"), 0)
        }
        return result
    }
}
