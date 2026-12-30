import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct CanvasAccessTests {
    private func available(_ view: NSView) -> [String] {
        (view.accessibilityCustomActions() ?? []).map(\.name)
    }
    private func action(_ name: String, on view: NSView) throws -> NSAccessibilityCustomAction {
        try #require(view.accessibilityCustomActions()?.first { $0.name == name })
    }
    private func perform(_ name: String, on view: NSView) throws {
        let a = try action(name, on: view)
        #expect(a.handler?() == true)
    }
    private func tab(_ window: NSWindow, _ flags: NSEvent.ModifierFlags) throws -> NSEvent {
        try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 1,
                windowNumber: window.windowNumber, context: nil, characters: "\t",
                charactersIgnoringModifiers: "\t",
                isARepeat: false, keyCode: 48))
    }

    @Test func keyLoop() throws {
        let window = PlanningCanvasTests().window()
        defer { window.close() }
        let editor = WorkspaceTests().sample()
        let before = NSTextField(string: "Before")
        let after = NSTextField(string: "After")
        let view = MapCanvas(editor: editor)
        window.autorecalculatesKeyViewLoop = false
        for (i, control) in [before, view, after].enumerated() {
            control.frame = CGRect(x: 18 + i * 280, y: 20, width: 240, height: 80)
            window.contentView?.addSubview(control)
        }
        before.nextKeyView = view
        view.nextKeyView = after
        after.nextKeyView = before
        #expect(view.focusRingType == .exterior && view.bounds.contains(view.focusRingMaskBounds))
        #expect(!view.focusRingMaskBounds.isEmpty)
        func focus() {
            #expect(window.makeFirstResponder(view))
            #expect(window.firstResponder === view)
        }
        focus()
        view.keyDown(with: try tab(window, [.control]))
        #expect(after.currentEditor() != nil && editor.draft == nil)
        focus()
        view.keyDown(with: try tab(window, [.control, .shift]))
        #expect(before.currentEditor() != nil && editor.draft == nil)
        focus()
        let normal = try tab(window, [])
        let shift = try tab(window, [.shift])
        let appSwitch = try tab(window, [.command])
        let boxed = try tab(window, [.option])
        #expect(!view.traverse(normal, fullAccess: false))
        #expect(!view.traverse(appSwitch, fullAccess: true))
        #expect(!view.traverse(boxed, fullAccess: true))
        #expect(view.traverse(normal, fullAccess: true) && after.currentEditor() != nil)
        focus()
        #expect(view.traverse(shift, fullAccess: true) && before.currentEditor() != nil)
        #expect(editor.draft == nil && editor.document.revision == 0)
    }

    @Test func enabledAndFocusable() throws {
        let panel = PlanningCanvasTests().window()
        defer { panel.close() }
        let editor = WorkspaceTests().sample()
        let canvas = MapCanvas(editor: editor)
        panel.contentView = canvas
        #expect(canvas.isAccessibilityEnabled())
        #expect(canvas.accessibilityPerformPress())
        #expect(panel.firstResponder === canvas && editor.draft == nil)
        editor.locking = true
        #expect(!canvas.isAccessibilityEnabled())
        #expect(!canvas.accessibilityPerformPress())
        #expect(!SlidePaper(editor: nil).isAccessibilityElement())
    }

    @Test func treeActions() throws {
        _ = NSApplication.shared
        print(
            "Access check: full keyboard access \(NSApp.isFullKeyboardAccessEnabled), VoiceOver \(NSWorkspace.shared.isVoiceOverEnabled)"
        )
        let editor = WorkspaceTests().sample()
        let view = MapCanvas(editor: editor)
        let original = editor.document.file
        #expect(!available(view).contains("Previous Idea"))
        #expect(!available(view).contains("Parent Idea"))
        try perform("First Child", on: view)
        #expect(editor.primary == "a")
        try perform("Next Idea", on: view)
        #expect(editor.primary == "c")
        try perform("Parent Idea", on: view)
        #expect(editor.primary == "a")
        try perform("Previous Idea", on: view)
        #expect(editor.primary == "r")
        #expect(editor.document.file == original)
        try perform("Collapse Branch", on: view)
        #expect(!available(view).contains("First Child") && !available(view).contains("Next Idea"))
        try perform("Expand Branch", on: view)
        try perform("Edit Idea", on: view)
        #expect(editor.draft?.id == "r" && available(view).isEmpty)
        editor.cancel()
        try perform("Add Branch", on: view)
        editor.commit("Platform")
        #expect(editor.current?.title == "Platform")
        editor.select(nil)
        try perform("First Idea", on: view)
        #expect(editor.primary == "r")
    }

    @Test func staleActionCannotModifyOrRetainADocument() throws {
        _ = NSApplication.shared
        weak var session: EditorSession?
        var last: NSAccessibilityCustomAction?
        do {
            let editor = WorkspaceTests().sample()
            session = editor
            let view = MapCanvas(editor: editor)
            let edit = try action("Edit Idea", on: view)
            editor.select("b")
            #expect(edit.handler?() == false && editor.draft == nil)
            last = try action("Add Branch", on: view)
            editor.locking = true
            #expect(last?.handler?() == false && editor.draft == nil && available(view).isEmpty)
            editor.locking = false
            editor.changeWorkspace(.radial)
            #expect(last?.handler?() == false && editor.draft == nil && available(view).isEmpty)
            editor.changeWorkspace(.map)
            try editor.document.edit("Replace", undo: nil) { $0 = MapFile(map: MindMap(title: "Changed")) }
            #expect(last?.handler?() == false && editor.draft == nil && available(view).isEmpty)
            editor.synchronize()
            last = try action("Add Branch", on: view)
        }
        #expect(session == nil && last?.handler?() == false)
    }

    @Test func alternateMaps() throws {
        _ = NSApplication.shared
        for mode in Workspace.allCases where mode.diagram != nil || mode == .spatial {
            let editor = WorkspaceTests().sample()
            editor.splitWorkspace(.beside, with: mode)
            editor.activate(.map)
            let view: NSView
            if mode == .spatial {
                view = SpatialCanvas(editor: editor)
            } else {
                let pane = try #require(editor.spaces.pane(mode))
                view = DiagramCanvas(editor: editor, pane: pane)
            }
            try perform("First Child", on: view)
            #expect(editor.spaces.active == mode && editor.primary == "a")
            try perform("Parent Idea", on: view)
            #expect(editor.primary == "r")
            try perform("Next Idea", on: view)
            #expect(editor.primary != "r")
            try perform("Edit Idea", on: view)
            #expect(editor.draft != nil)
            editor.cancel()
        }
    }
    @Test func timeAndProject() throws {
        _ = NSApplication.shared
        for mode in [Workspace.project, .time] {
            let editor = try PlanningTests().sample()
            editor.changeWorkspace(mode)
            let pane = try #require(editor.activeSchedule)
            let view = ScheduleChart(editor: editor, pane: pane)
            let order = try #require(pane.scene?.layout.order)
            let id = try #require(order.first)
            editor.select(id)
            try perform("Next Task", on: view)
            #expect(editor.primary == order.dropFirst().first)
            try perform("Previous Task", on: view)
            #expect(editor.primary == id)
            editor.select("a")
            try perform("Edit Task", on: view)
            #expect(editor.plan != nil)
        }
    }
    @Test func slidesAndSource() throws {
        _ = NSApplication.shared
        let editor = WorkspaceTests().sample()
        editor.changeWorkspace(.presentation)
        let view = SlidePaper(editor: editor)
        #expect(available(SlidePaper(editor: nil)).isEmpty)
        try perform("Next Slide", on: view)
        #expect(editor.presentation.index == 1)
        try perform("Previous Slide", on: view)
        #expect(editor.presentation.index == 0)
        try perform("Edit Speaker Notes", on: view)
        #expect(editor.presentation.dialog == .notes)
        editor.presentation.dialog = nil
        editor.select("r")
        let source = try #require(SlideSource(editor))
        let map = SlideSourceCanvas(source)
        try perform("Next Idea", on: map)
        #expect(source.ids == ["a"] && editor.primary == "r")
        try perform("Add Next Idea", on: map)
        #expect(source.ids == ["a", "c"])
        try perform("Previous Idea", on: map)
        #expect(source.ids == ["a"])
        #expect(!available(map).contains("Edit Idea"))
    }
}
