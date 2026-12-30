import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct SpatialCanvasTests {
    @Test func keyboardAndTracking() throws {
        _ = NSApplication.shared
        let shape = SpatialEditorTests()
        let editor = shape.example()
        let pane = editor.space
        let panel = NSWindow(
            contentRect: CGRect(origin: .zero, size: shape.size), styleMask: .borderless,
            backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        defer { panel.close() }
        let view = SpatialCanvas(editor: editor)
        panel.contentView = view
        func refresh() {
            view.refresh(scene: pane.scene, lens: pane.lens, selected: editor.selection, draft: editor.draft)
        }
        refresh()
        #expect(view.accessibilityLabel() == "3D Map")
        func event(_ type: NSEvent.EventType, _ at: CGPoint, flags: NSEvent.ModifierFlags = [], count: Int = 1)
            throws -> NSEvent
        {
            try #require(
                NSEvent.mouseEvent(
                    with: type, location: view.convert(at, to: nil), modifierFlags: flags,
                    timestamp: 0, windowNumber: panel.windowNumber, context: nil, eventNumber: 1,
                    clickCount: count, pressure: 1))
        }
        func key(_ code: UInt16, flags: NSEvent.ModifierFlags = []) throws {
            let key = try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: flags,
                    timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: "",
                    charactersIgnoringModifiers: "",
                    isARepeat: false, keyCode: code))
            view.keyDown(with: key)
        }
        let start = try #require(view.projection?.labels.first { $0.key == "a" }).frame.center
        let end = start.offset(by: CGSize(width: 60, height: -40))
        view.mouseDown(with: try event(.leftMouseDown, start))
        #expect(editor.primary == "a")
        view.mouseDragged(with: try event(.leftMouseDragged, end))
        try key(53)
        view.mouseUp(with: try event(.leftMouseUp, end))
        #expect(editor.document.revision == 0)
        view.mouseDown(with: try event(.leftMouseDown, start, flags: .shift))
        view.mouseDragged(with: try event(.leftMouseDragged, end, flags: .shift))
        view.mouseUp(with: try event(.leftMouseUp, end, flags: .shift))
        #expect(editor.document.revision == 1 && (editor.current?.spatial.offset.y ?? 0) > 0)
        refresh()
        let title = try #require(view.projection?.labels.first { $0.key == "a" }).frame.center
        let menu = try #require(view.menu(for: try event(.rightMouseDown, title)))
        #expect(menu.items.contains { $0.title == "Edit Idea" })
        view.mouseDown(with: try event(.leftMouseDown, title, count: 2))
        refresh()
        #expect(view.subviews.contains { $0 is NSTextField } && editor.draft?.id == "a")
        editor.commit("New title")
        refresh()
        if NSApp.isFullKeyboardAccessEnabled {
            let add = try #require(view.accessibilityCustomActions()?.first { $0.name == "Add Branch" })
            #expect(add.handler?() == true)
        } else {
            try key(48)
        }
        #expect(editor.current?.parent == "a")
        editor.cancel()
        let before = pane.orbit
        for flags: NSEvent.ModifierFlags in [[], .option] {
            view.mouseDown(with: try event(.leftMouseDown, CGPoint(x: 1, y: 1), flags: flags))
            view.mouseDragged(with: try event(.leftMouseDragged, CGPoint(x: 60, y: 25), flags: flags))
            try key(53)
            #expect(pane.orbit == before)
        }
        view.mouseDown(with: try event(.leftMouseDown, CGPoint(x: 1, y: 1)))
        view.mouseDragged(with: try event(.leftMouseDragged, CGPoint(x: 15, y: 5)))
        view.mouseUp(with: try event(.leftMouseUp, CGPoint(x: 101, y: 51)))
        #expect(abs(pane.orbit.yaw - before.yaw + 36) < 0.001)
        pane.reset()
        try key(124, flags: .option)
        #expect(pane.orbit.yaw != before.yaw)
        view.selectAll(nil)
        #expect(editor.selection.count == 4)
    }
}
