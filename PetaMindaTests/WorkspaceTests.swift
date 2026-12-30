import AppKit
import MindaCore
import MindaGeometry
import MindaFiles
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct WorkspaceTests {
    func sample() -> EditorSession {
        var map = MindMap(title: "Station", id: "r")
        map.ideas += [
            Idea(id: "a", parent: "r", title: "Arrival"), Idea(id: "b", parent: "r", title: "Board"),
            Idea(id: "c", parent: "a", title: "Tickets"),
        ]
        return EditorSession(document: MapDocument(MapFile(map: map)))
    }
    @Test func workspacesShareGraphAndSelection() throws {
        let editor = sample()
        let original = editor.document.file
        editor.select("c")
        editor.splitWorkspace(.beside)
        #expect(editor.spaces.first == .map && editor.spaces.second == .web)
        let web = try #require(editor.spaces.pane(.web))
        let old = web.camera
        editor.activate(.web)
        editor.zoomActive(1.8)
        #expect(web.camera != old && editor.camera.scale == 1)
        let retained = web.camera
        for mode in Workspace.allCases where mode.diagram != nil {
            editor.changeWorkspace(mode)
            let diagram = try #require(editor.activeDiagram)
            #expect(diagram.scene?.layout.nodes["c"] != nil && editor.spaces.first == .map)
            #expect(editor.primary == "c")
            editor.activate(.map)
            #expect(editor.activeDiagram == nil)
            editor.activate(mode)
        }
        editor.splitWorkspace(.below)
        #expect(editor.spaces.axis == .below)
        #expect(editor.document.file == original && editor.document.revision == 0)
        editor.rename()
        editor.commit("Transit card")
        editor.endSplit()
        #expect(editor.spaces.first == .radial && editor.spaces.second == nil)
        editor.changeWorkspace(.map)
        #expect(editor.current?.title == "Transit card" && editor.primary == "c")
        editor.changeWorkspace(.web)
        #expect(editor.activeDiagram?.camera == retained)
        editor.splitWorkspace(.beside)
        editor.changeWorkspace(.map)
        #expect(editor.spaces.first == .map && editor.spaces.second == .web)
    }

    @Test func boardWorksWithoutMovingBranches() throws {
        let editor = sample()
        editor.changeWorkspace(.brainstorm)
        let canvas = try #require(editor.activeDiagram)
        let original = editor.document.file
        editor.select("b")
        editor.newCard(.group)
        editor.cancel()
        #expect(editor.document.file == original)
        editor.newCard(.list)
        editor.commit("Platform")
        let list = try #require(editor.current)
        #expect(list.diagram.card == .list && list.parent == "b")
        editor.newCard(.idea, small: true)
        editor.commit("Departure")
        #expect(editor.current?.diagram.small == true)
        let previous = editor.document.file
        let book = UndoManager()
        book.groupsByEvent = false
        editor.undo = book
        editor.setSelection(["b", list.id])
        book.beginUndoGrouping()
        editor.moveDiagram(by: CGSize(width: 24, height: -36), in: canvas)
        book.endUndoGrouping()
        #expect(editor.document.file.map.idea("b")?.diagram.boardOffset == CGSize(width: 24, height: -36))
        #expect(editor.document.file.map.idea(list.id)?.diagram.boardOffset == .zero)
        #expect(editor.document.file.map.ideas.map(\.position) == previous.map.ideas.map(\.position))
        book.undo()
        editor.synchronize()
        #expect(editor.document.file == previous)
        editor.undo = nil
        editor.setSelection(["a", "b"])
        let startA = try #require(canvas.scene?.layout.nodes["a"]?.center)
        let startB = try #require(canvas.scene?.layout.nodes["b"]?.center)
        editor.swapCards()
        #expect(canvas.scene?.layout.nodes["a"]?.center == startB)
        #expect(canvas.scene?.layout.nodes["b"]?.center == startA)
        editor.resetPlacement(.brainstorm)
        #expect(canvas.scene?.layout.nodes["b"]?.center == startB)
        editor.setDiagramOptions("Business") { $0.business = true }
        editor.changeCards("Color") { $0.fill = "#AABBCC" }
        #expect(try NativePackage.decode(NativePackage.encode(editor.document.file)) == editor.document.file)
    }

    @Test func focusBreadcrumbsAndWeights() throws {
        let editor = sample()
        editor.changeWorkspace(.web)
        let web = try #require(editor.activeDiagram)
        editor.focusDiagram(on: "a", in: web)
        #expect(web.scene?.layout.nodes.count == 2 && web.focus == "a")
        web.showAncestors = true
        editor.refreshDiagrams()
        #expect(web.scene?.layout.nodes.count == 3)
        editor.select("b", reveal: true)
        #expect(web.focus == nil && web.scene?.layout.nodes.count == 4)
        editor.changeWorkspace(.organization)
        editor.changeCards("Report") {
            $0.subtitle = "Gate lead"; $0.vertical = true
        }
        #expect(editor.activeDiagram?.scene?.layout.nodes["b"]?.subtitle != nil)
        editor.changeWorkspace(.radial)
        let radial = try #require(editor.activeDiagram)
        let old = try #require(radial.scene?.layout.nodes["b"]?.sector)
        editor.setImportance(3)
        let changed = try #require(radial.scene?.layout.nodes["b"]?.sector)
        #expect(changed.extent > old.extent)
        editor.dropDiagram("b", on: "a", in: radial, reparent: false)
        #expect(try editor.document.file.map.index().children["r"] == ["b", "a"])
        editor.dropDiagram("a", on: "c", in: radial, reparent: true)
        #expect(editor.document.file.map.idea("a")?.parent == "r")
        editor.changeWorkspace(.groups)
        let groups = try #require(editor.activeDiagram)
        editor.dropDiagram("b", on: "a", in: groups, reparent: true)
        #expect(editor.document.file.map.idea("b")?.parent == "a")
        editor.select("a")
        editor.fold()
        #expect(groups.scene?.layout.nodes["b"] == nil)
        editor.expandGroup("a", in: groups)
        #expect(groups.scene?.layout.nodes["b"] != nil)
    }
}

extension WorkspaceTests {
    @Test func diagramNavigationAndResize() throws {
        let editor = sample()
        editor.changeWorkspace(.web)
        let web = try #require(editor.activeDiagram)
        web.resize(CGSize(width: 620, height: 500))
        editor.select("a")
        for (direction, target) in [(EditorSession.Direction.right, "c"), (.left, "a"), (.up, "b"), (.down, "a")] {
            editor.navigateDiagram(direction, in: web)
            #expect(editor.primary == target)
        }
        let old = web.camera
        web.zoom(2)
        web.pan(CGSize(width: 18, height: 13))
        let top = web.camera.world(web.center)
        web.resize(CGSize(width: 720, height: 580))
        #expect(web.camera.world(web.center).distance(to: top) < 0.001)
        #expect(old.scale * 2 == web.camera.scale)
        let before = try #require(web.scene?.layout.nodes["a"])
        editor.moveDiagram(by: CGSize(width: -54, height: 19), in: web)
        #expect(web.scene?.layout.nodes["a"]?.center == before.center.offset(by: CGSize(width: -54, height: 19)))
        web.fit()
        editor.focusDiagram(on: "a", in: web)
        editor.navigateDiagram(.left, in: web)
        #expect(web.focus == "r" && editor.breadcrumbs(for: web) == ["r"])
        editor.changeWorkspace(.organization)
        editor.select("c")
        let chart = try #require(editor.activeDiagram)
        editor.navigateDiagram(.up, in: chart)
        #expect(editor.primary == "a")
        editor.changeWorkspace(.radial)
        let pane = try #require(editor.activeDiagram)
        let original = editor.document.file
        let sector = try #require(pane.scene?.layout.nodes["a"]?.sector)
        let handle = sector.point(angle: sector.start + sector.extent)
        let start = try #require(DiagramWeight(editor: editor, pane: pane, id: "a"))
        #expect(abs(start.weight(at: handle) - 1) < 0.001)
        #expect(abs(start.weight(at: sector.point(angle: sector.start + sector.extent / 2)) - 1 / 3) < 0.001)
        #expect(start.weight(at: sector.point(angle: sector.start + sector.extent * 1.48)) > 2.5)
        let drag = DiagramDrag(
            editor: editor, pane: pane, source: "a", start: pane.camera.view(handle), weight: start)
        let end = pane.camera.view(sector.point(angle: sector.start + sector.extent / 2))
        #expect(editor.document.file == original)
        editor.rename()
        editor.commit("Revised")
        drag.finish(editor: editor, pane: pane, at: end, reparent: false)
        #expect(editor.current?.diagram.importance == 1)
    }

    @Test func pointerTransactions() throws {
        let editor = sample()
        editor.changeWorkspace(.brainstorm)
        let pane = try #require(editor.activeDiagram)
        pane.resize(CGSize(width: 760, height: 660))
        let scene = try #require(pane.scene)
        let a = try #require(scene.layout.nodes["a"])
        let b = try #require(scene.layout.nodes["b"])
        let start = pane.camera.view(b.center), end = pane.camera.view(a.anchor)
        editor.select("b")
        let drag = DiagramDrag(editor: editor, pane: pane, source: "b", start: start)
        drag.finish(editor: editor, pane: pane, at: start, reparent: false)
        #expect(editor.document.revision == 0)
        drag.finish(editor: editor, pane: pane, at: end, reparent: true)
        #expect(editor.current?.parent == "a" && editor.current?.diagram.boardOffset == .zero)
        let earlier = editor.document.file
        editor.setSelection(["a", "b"])
        #expect(!editor.canSwapCards)
        editor.swapCards()
        #expect(editor.document.file == earlier)
        editor.select("a")
        editor.changeWorkspace(.radial)
        let radial = try #require(editor.activeDiagram)
        #expect(DiagramWeight(editor: editor, pane: radial, id: "a") == nil)
        editor.select("b")
        let weight = try #require(DiagramWeight(editor: editor, pane: radial, id: "b"))
        let point = try #require(radial.scene?.layout.nodes["b"]?.sector)
        let change = DiagramDrag(editor: editor, pane: radial, source: "b", start: weight.handle, weight: weight)
        change.finish(
            editor: editor, pane: radial, at: point.point(angle: point.start + point.extent / 2), reparent: false)
        #expect(abs((editor.current?.diagram.importance ?? 0) - 1 / 3) < 0.001)
    }
}

extension WorkspaceTests {
    @Test func compactViewports() throws {
        let editor = sample()
        editor.changeWorkspace(.radial)
        let pane = try #require(editor.activeDiagram)
        let bounds = try #require(pane.scene?.bounds)
        pane.resize(CGSize(width: 640, height: 179))
        let projection = pane.camera.view(bounds)
        #expect(projection.height >= 110 && projection.maxY < 179 - 40)
        editor.select("a", reveal: true)
        #expect(pane.fitting)
        editor.focusDiagram(on: "a", in: pane)
        let next = try #require(pane.scene?.bounds)
        #expect(pane.camera.view(next).minY >= 40)
    }
}

extension WorkspaceTests {
    @Test func focusedInsertionAndReentry() throws {
        let editor = sample()
        editor.changeWorkspace(.web)
        let pane = try #require(editor.activeDiagram)
        editor.focusDiagram(on: "a", in: pane)
        editor.insert(peer: true)
        let id = try #require(editor.draft?.id)
        #expect(pane.scene?.layout.nodes[id] != nil && pane.focus == nil)
        editor.commit("Gift shop")
        #expect(editor.primary == id && editor.current?.parent == "r")
        editor.focusDiagram(on: "a", in: pane)
        editor.changeWorkspace(.map)
        editor.select("b")
        editor.changeWorkspace(.web)
        #expect(pane.focus == nil && pane.scene?.layout.nodes["b"] != nil)
        editor.rename()
        editor.changeWorkspace(.groups)
        #expect(editor.spaces.first == .web)
        editor.cancel()
    }
    @Test func diagramsFollowResults() async throws {
        let editor = FindSessionTests().sample()
        editor.changeWorkspace(.brainstorm)
        editor.splitWorkspace(.beside, with: .organization)
        let original = editor.document.file
        editor.openFind()
        editor.find.query.text = "cloud"
        editor.find.query.field = .comments
        editor.find.query.mode = .showChildren
        await editor.findNow()
        editor.setFiltered(true)
        #expect(editor.spaces.visible.count == 2)
        for pane in editor.spaces.visible { #expect(pane.scene?.layout.order == ["d"]) }
        editor.closeFind()
        for pane in editor.spaces.visible { #expect(pane.scene?.layout.order == ["sky", "b"]) }
        #expect(editor.document.file == original)
    }
}
