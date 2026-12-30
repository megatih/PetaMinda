import AppKit
import MindaCore
import MindaGeometry
import MindaFiles
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct SpatialEditorTests {
    let size = CGSize(width: 856, height: 580)
    func example() -> EditorSession {
        var map = MindMap(title: "Forest", id: "r")
        map.ideas += [
            Idea(id: "a", parent: "r", title: "Crown", position: CGPoint(x: 320, y: 90)),
            Idea(id: "b", parent: "r", title: "Roots", position: CGPoint(x: -275, y: -56)),
            Idea(id: "c", parent: "a", title: "Nest", position: CGPoint(x: 535, y: -152)),
        ]
        let editor = EditorSession(document: MapDocument(MapFile(map: map)))
        editor.changeWorkspace(.spatial)
        editor.space.resize(size)
        return editor
    }

    @Test func workspaceInteroperation() throws {
        let editor = example()
        #expect(Workspace.allCases.count == 10 && editor.spaceActive)
        #expect(editor.space.scene?.layout.nodes.count == 4)
        let first = editor.document.file
        let stage = editor.space
        let initial = stage.orbit
        editor.zoomActive(1.75)
        #expect(abs(editor.activeScale - 1.75) < 0.001)
        #expect(editor.camera.scale == 1 && initial.distance > stage.orbit.distance)
        stage.turn(34, -21)
        stage.pan(CGSize(width: 85, height: 0))
        let orbit = stage.orbit
        editor.splitWorkspace(.beside)
        editor.activate(.map)
        editor.select("b", reveal: true)
        editor.activate(.spatial)
        #expect(stage.orbit.distance == orbit.distance && stage.orbit.yaw == orbit.yaw)
        editor.navigateSpace(.right)
        #expect(editor.primary == "r")
        editor.select("a")
        editor.fold()
        #expect(stage.scene?.layout.nodes.count == 3)
        editor.fold()
        #expect(stage.scene?.layout.nodes.count == 4)
        editor.insert()
        let id = try #require(editor.draft?.id)
        #expect(stage.scene?.layout.node(id) != nil)
        editor.cancel()
        #expect(editor.document.file == first)
        editor.changeWorkspace(.web)
        #expect(stage.scene == nil)
        editor.changeWorkspace(.spatial)
        #expect(stage.orbit.yaw == orbit.yaw)
        editor.space.reset()
        #expect(stage.orbit == initial)
    }

    @Test func savedCameraAndPoses() throws {
        let editor = example()
        let positions = editor.document.file.map.ideas.map(\.position)
        let pane = editor.space
        editor.setSelection(["a", "b"])
        editor.chooseObject(.tree)
        editor.adjustPose("Height") { $0.offset.y = 110 }
        editor.adjustPose("Orientation") { $0.yaw = 36 }
        let item = try #require(pane.scene?.layout.node("a"))
        #expect(item.center.y > 70 && item.model == .tree)
        pane.fit(on: Set(editor.selection))
        pane.turn(60, 14)
        editor.zoomActive(1.86)
        let saved = pane.orbit
        editor.saveOrbit()
        pane.reset()
        #expect(saved != pane.orbit)
        pane.restore()
        #expect(pane.orbit == saved)
        editor.spaceOptions("Lock Zoom") { $0.zoomLocked = true }
        editor.zoomActive(3)
        #expect(pane.orbit == saved)
        editor.spaceOptions("Settings") {
            $0.showObjects = false; $0.labels = .selection; $0.sky = .midnight
        }
        #expect(pane.scene?.layout.node("b")?.model == nil)
        let fresh = try NativePackage.decode(NativePackage.encode(editor.document.file))
        #expect(fresh == editor.document.file)
        #expect(fresh.map.ideas.map(\.position) == positions)
        let b = EditorSession(document: MapDocument(fresh))
        b.changeWorkspace(.spatial)
        b.space.resize(size)
        #expect(b.space.orbit == saved)
        editor.select("a")
        editor.clearPose()
        #expect(editor.current?.spatial == SpatialIdea())
        editor.select("b")
        #expect(editor.current?.spatial.object == .tree)
        editor.saveOrbit(clear: true)
        #expect(editor.document.file.map.space.saved == nil)
    }

    @Test func dragsAndUndo() throws {
        let editor = example()
        let pane = editor.space
        let lens = try #require(pane.lens)
        let node = try #require(pane.scene?.layout.node("a"))
        let start = try #require(lens.project(node.center)).point
        let end = start.offset(by: CGSize(width: 50, height: -20))
        editor.setSelection(["a", "c"])
        let drag = SpatialDrag(editor: editor, source: node, lens: lens, start: start, raise: false)
        let other = SpatialDrag(editor: editor, source: node, lens: lens, start: start, raise: true)
        #expect(other.delta(end).y > 0 && other.delta(end).x == 0)
        #expect(abs(drag.delta(end).y) < 0.001)
        let original = editor.document.file
        let book = UndoManager()
        book.groupsByEvent = false
        editor.undo = book
        book.beginUndoGrouping()
        drag.finish(editor, at: end)
        book.endUndoGrouping()
        let next = editor.document.file
        #expect(next != original)
        #expect(next.map.ideas[1].spatial.offset == next.map.ideas[3].spatial.offset)
        #expect(next.map.ideas[1].position == original.map.ideas[1].position)
        other.finish(editor, at: end)
        #expect(editor.document.file == next)
        book.undo()
        editor.synchronize()
        #expect(editor.document.file == original)
    }
}
