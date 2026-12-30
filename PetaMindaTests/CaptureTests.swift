import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct CaptureTests {
    @Test func childEntryAndCancellation() throws {
        let editor = WorkspaceTests().sample()
        editor.changeWorkspace(.web)
        let web = try #require(editor.activeDiagram)
        editor.select("a")
        let original = editor.document.file
        let book = UndoManager()
        book.groupsByEvent = false
        editor.undo = book
        editor.captureBubble()
        let id = try #require(editor.draft?.id)
        #expect(web.scene?.layout.nodes[id] != nil)
        #expect(editor.current?.parent == "a")
        #expect(editor.document.file == original)
        book.beginUndoGrouping()
        editor.commit("  Four   words   or more   ")
        book.endUndoGrouping()
        #expect(editor.primary == "a" && editor.current?.title == "Arrival")
        #expect(editor.document.file.map.idea(id)?.kind == .box)
        book.undo()
        editor.synchronize()
        #expect(editor.document.file == original)
        editor.undo = nil
        for text in ["", "     ", "\t"] {
            editor.captureBubble()
            editor.commit(text, addingChild: true)
            #expect(editor.draft == nil && editor.document.file == original)
        }
        editor.captureBubble()
        editor.cancel()
        #expect(editor.primary == "a" && editor.document.file == original)
        editor.captureBubble()
        editor.commit("駅の時刻表")
        #expect(editor.primary == "a")
        #expect(editor.document.file.map.ideas.contains { $0.title == "駅の時刻表" && $0.kind == .branch })
        editor.captureBubble()
        let second = try #require(editor.draft?.id)
        editor.commit("Train to Osaka", addingChild: true)
        #expect(editor.document.file.map.idea(second)?.kind == .branch)
        #expect(editor.draft != nil && editor.current?.parent == second)
        editor.cancel()
        editor.select("b")
        editor.insert(.child)
        editor.commit("Explicit long branch stays open")
        #expect(editor.current?.kind == .branch && editor.primary != "b")
        editor.changeWorkspace(.groups)
        editor.captureBubble()
        #expect(editor.draft == nil)
    }

    @Test func visualDirections() throws {
        let editor = WorkspaceTests().sample()
        editor.changeWorkspace(.web)
        let web = try #require(editor.activeDiagram)
        let nodes = try #require(web.scene?.layout.nodes)
        let here = try #require(nodes["a"]?.anchor)
        let there = try #require(nodes["b"]?.anchor)
        // Deliberately override the tree order with positions.
        for direction in BubbleDirection.allCases {
            editor.select("b")
            editor.resetPlacement(.web)
            let delta = direction.vector
            editor.moveDiagram(
                by: CGSize(width: here.x + delta.width * 8 - there.x, height: here.y + delta.height * 8 - there.y),
                in: web)
            editor.select("a")
            editor.navigateBubbles(direction, in: web)
            #expect(editor.primary == "b")
        }
        editor.select(nil)
        editor.navigateBubbles(.up, in: web)
        #expect(editor.primary == web.scene?.layout.order.first)
    }

    @Test func drawWithoutMoving() throws {
        _ = NSApplication.shared
        let panel = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 850, height: 600), styleMask: .borderless, backing: .buffered,
            defer: false)
        panel.isReleasedWhenClosed = false
        defer { panel.close() }
        let editor = WorkspaceTests().sample()
        editor.changeWorkspace(.brainstorm)
        let pane = try #require(editor.activeDiagram)
        let view = DiagramCanvas(editor: editor, pane: pane)
        panel.contentView = view
        pane.resize(view.bounds.size)
        func mouse(_ type: NSEvent.EventType, _ id: IdeaID?) throws -> NSEvent {
            var point = CGPoint(x: 3, y: 3)
            if let id {
                let node = try #require(pane.scene?.layout.nodes[id])
                point = pane.camera.view(node.title.center)
            }
            return try #require(
                NSEvent.mouseEvent(
                    with: type, location: view.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                    windowNumber: panel.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        }
        func draw(_ from: IdeaID, _ to: IdeaID?, cancel: Bool = false) throws {
            view.mouseDown(with: try mouse(.leftMouseDown, from))
            view.mouseDragged(with: try mouse(.leftMouseDragged, to))
            if cancel { pane.connection = nil }
            view.mouseUp(with: try mouse(.leftMouseUp, to))
        }
        func click(_ id: IdeaID?) throws {
            view.mouseDown(with: try mouse(.leftMouseDown, id))
            view.mouseUp(with: try mouse(.leftMouseUp, id))
        }
        let original = editor.document.file
        pane.connection = .init(repeated: true)
        try draw("a", nil)
        try draw("a", "b", cancel: true)
        #expect(editor.document.file == original)
        pane.connection = .init(repeated: true)
        try draw("a", "b")
        #expect(editor.document.file.map.connections.count == 1)
        #expect(pane.connection?.origin == nil && pane.connecting)
        try click("a")
        #expect(pane.connection?.origin == "a")
        try click("c")
        #expect(editor.document.file.map.connections.count == 2)
        try draw("a", "b")
        try click("b")
        try click("b")
        #expect(editor.document.file.map.connections.count == 2)
        #expect(editor.document.file.map.ideas == original.map.ideas)
        pane.connection = .init(repeated: false, origin: "c")
        try click("b")
        #expect(!pane.connecting && editor.selectedConnection?.from == "c")
        #expect(editor.selectedConnection?.to == "b")
        pane.connection = .init(repeated: true, origin: "b")
        view.mouseDown(with: try mouse(.leftMouseDown, "c"))
        editor.setDiagramOptions("Change Paper") { $0.business = true }
        view.mouseUp(with: try mouse(.leftMouseUp, "r"))
        #expect(editor.document.file.map.connections.count == 3)
        editor.changeWorkspace(.web)
        #expect(!pane.connecting)
    }
}
