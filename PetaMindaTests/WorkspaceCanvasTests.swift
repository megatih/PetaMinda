import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

/// Exercise NSView's responders directly in a private, unordered window.
/// These checks never post events to other applications or change desktop focus.
@MainActor struct WorkspaceCanvasTests {
    @Test func activeDraftOnly() throws {
        _ = NSApplication.shared
        let editor = WorkspaceTests().sample()
        editor.splitWorkspace(.beside)
        let web = try #require(editor.spaces.pane(.web))
        let mapView = MapCanvas(editor: editor)
        let view = DiagramCanvas(editor: editor, pane: web)
        let size = CGSize(width: 560, height: 460)
        editor.resize(size)
        web.resize(size)
        mapView.setFrameSize(size)
        view.setFrameSize(size)
        func refresh() {
            mapView.refresh(
                scene: editor.scene, camera: editor.camera, selection: editor.selection,
                draft: editor.spaces.active == .map ? editor.draft : nil)
            view.refresh(
                scene: web.scene, camera: web.camera, selection: editor.selection, hits: [],
                draft: editor.activeDiagram === web ? editor.draft : nil, connecting: false)
        }
        for mode in [Workspace.map, .web] {
            editor.activate(mode)
            editor.insert()
            refresh()
            let id = try #require(editor.draft?.id)
            #expect(web.scene?.layout.nodes[id] != nil && editor.scene?.regions[id] != nil)
            let visible = mode == .map ? mapView.subviews : view.subviews
            let hidden = mode == .map ? view.subviews : mapView.subviews
            let field = try #require(visible.compactMap { $0 as? NSTextField }.first)
            #expect(hidden.compactMap { $0 as? NSTextField }.isEmpty)
            #expect(field.frame.maxX <= size.width && field.frame.minY >= 0)
            editor.cancel()
            refresh()
            #expect(mapView.subviews.isEmpty && view.subviews.isEmpty)
        }
        #expect(editor.document.revision == 0)
    }

    @Test func directAppKitInteractions() throws {
        _ = NSApplication.shared
        let panel = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 800, height: 540), styleMask: .borderless, backing: .buffered,
            defer: false)
        panel.isReleasedWhenClosed = false
        defer { panel.close() }
        let editor = WorkspaceTests().sample()
        for mode in Workspace.allCases where mode.diagram != nil {
            editor.changeWorkspace(mode)
            let pane = try #require(editor.activeDiagram)
            let view = DiagramCanvas(editor: editor, pane: pane)
            panel.contentView = view
            pane.resize(view.bounds.size)
            view.refresh(
                scene: pane.scene, camera: pane.camera, selection: editor.selection, hits: ["b"], draft: nil,
                connecting: false)
            try #require(view.accessibilityLabel() == mode.name)
            let scene = try #require(pane.scene)
            func pointer(_ type: NSEvent.EventType, _ point: CGPoint, count: Int = 1) throws -> NSEvent {
                try #require(
                    NSEvent.mouseEvent(
                        with: type, location: view.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                        windowNumber: panel.windowNumber, context: nil, eventNumber: 1, clickCount: count,
                        pressure: 1))
            }
            func key(_ code: UInt16) throws {
                let event = try #require(
                    NSEvent.keyEvent(
                        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                        windowNumber: panel.windowNumber, context: nil, characters: "",
                        charactersIgnoringModifiers: "", isARepeat: false, keyCode: code))
                view.keyDown(with: event)
            }
            let a = try #require(scene.layout.nodes["a"])
            let start = pane.camera.view(a.title.center)
            let end = start.offset(by: CGSize(width: 12, height: 6))
            view.mouseDown(with: try pointer(.leftMouseDown, start))
            #expect(editor.primary == "a")
            view.mouseDragged(with: try pointer(.leftMouseDragged, end))
            let revision = editor.document.revision
            try key(53)
            view.mouseUp(with: try pointer(.leftMouseUp, end))
            #expect(editor.document.revision == revision)
            let menu = try #require(view.menu(for: try pointer(.rightMouseDown, start)))
            #expect(menu.items.contains { $0.title == "Edit Idea" })
            view.mouseDown(with: try pointer(.leftMouseDown, start, count: 2))
            #expect(editor.draft?.id == "a")
            editor.cancel()
            if NSApp.isFullKeyboardAccessEnabled {
                let add = try #require(view.accessibilityCustomActions()?.first { $0.name == "Add Branch" })
                #expect(add.handler?() == true)
            } else {
                try key(48)
            }
            #expect(editor.current?.parent == "a")
            editor.cancel()
            view.selectAll(nil)
            #expect(editor.selection.count == 4)
            editor.select("a")
            try key(49)
            editor.commit("Read " + mode.name)
            #expect(editor.displayFile.map.idea("a")?.title == "Read " + mode.name)
            let pixels = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: pixels)
            #expect(pixels.pixelsWide >= 800 && pixels.pixelsHigh >= 540)
        }
    }
}
