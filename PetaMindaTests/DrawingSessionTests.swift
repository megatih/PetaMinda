import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
struct DrawingSessionTests {
    private func makeEditor() throws -> EditorSession {
        var map = MindMap(title: "Team", id: "r")
        map.ideas += [
            Idea(id: "a", parent: "r", title: "Roles", position: CGPoint(x: 300, y: 10)),
            Idea(id: "b", parent: "r", title: "People", position: CGPoint(x: 270, y: 250)),
            Idea(id: "c", parent: "a", title: "Designer", position: CGPoint(x: 500, y: -20)),
        ]
        let editor = EditorSession(document: MapDocument(MapFile(map: map)))
        editor.select("a")
        return editor
    }

    @Test func routeControlPointsAndUndo() throws {
        let e = try makeEditor()
        e.select("b", extending: true)
        e.addRelationship()
        let id = try #require(e.selectedConnection?.id)
        let bend = CGPoint(x: 468, y: 90)
        try e.apply(.link(id), to: bend)
        let original = try #require(e.selectedConnection)
        #expect(!e.handles.isEmpty)
        let history = UndoManager()
        history.groupsByEvent = false
        e.undo = history
        history.beginUndoGrouping()
        e.changeConnection("Reorient") { $0.paint.route = .horizontalCurve }
        history.endUndoGrouping()
        #expect(e.selectedConnection?.points == [bend])
        #expect(e.selectedConnection?.paint.route == .horizontalCurve && e.handles.isEmpty)
        let sample = try #require(e.scene?.relationships[id]?.curve.at(0.5).position)
        #expect(e.scene?.hitAnnotation(at: sample) == .connection(id))
        history.undo()
        e.synchronize()
        #expect(e.selectedConnection == original)
        #expect(!e.handles.isEmpty)
        history.redo()
        e.synchronize()
        #expect(e.selectedConnection?.paint.route == .horizontalCurve)
        e.undo = nil
        e.changeConnection("Return to Bend") { $0.paint.route = .curved }
        #expect(e.selectedConnection == original)
    }

    @Test func jointSelection() throws {
        let e = try makeEditor()
        var inside = "", outside = "", boundary = "", unrelated = ""
        e.edit("Annotations") { f in
            inside = try f.map.connect("a", to: "c")
            outside = try f.map.connect("c", to: "b")
            boundary = try f.map.enclose(["a"])
            unrelated = try f.map.enclose(["b"])
        }
        e.select("a")
        let before = e.document.file
        e.selectBranchWithAnnotations()
        #expect(e.selection == ["a", "c"])
        #expect(e.relatedMarks == [.connection(inside), .connection(outside), .boundary(boundary)])
        #expect(!e.relatedMarks.contains(.boundary(unrelated)))
        #expect(e.ready && e.document.file == before)
        let part = try MapFragment(before, ids: Set(e.selection))
        #expect(part.map.connections.map(\.id) == [inside])
        #expect(part.map.boundaries.map(\.id) == [boundary])
        let history = UndoManager()
        history.groupsByEvent = false
        e.undo = history
        history.beginUndoGrouping()
        e.setRelatedInk("#F7F0EB")
        history.endUndoGrouping()
        #expect(e.document.file.map.boundaries.map(\.ink) == ["#F7F0EB", before.map.boundaries[1].ink])
        #expect(e.document.file.map.connections.allSatisfy { $0.ink == "#F7F0EB" })
        #expect(e.document.file.map.ideas == before.map.ideas)
        history.undo()
        e.synchronize()
        #expect(e.document.file == before)
        e.undo = nil
        e.select("a")
        e.select(.branch)
        #expect(e.selection == ["a", "c"] && e.relatedMarks.isEmpty)
        e.setRelatedInk("#FF0000")
        #expect(e.document.file == before)
        e.select("a")
        e.fold()
        e.selectBranchWithAnnotations()
        #expect(e.relatedMarks == [.boundary(boundary)])
        e.delete()
        #expect(e.relatedMarks.isEmpty)
        #expect(e.document.file.map.connections.isEmpty)
        #expect(e.document.file.map.boundaries.map(\.id) == [unrelated])
    }

    @Test func drawCancelAndUndo() throws {
        let e = try makeEditor()
        let history = UndoManager()
        history.groupsByEvent = false
        e.undo = history
        let original = e.document.file
        let samples = [CGPoint(x: 300, y: 10), CGPoint(x: 410, y: 140), CGPoint(x: 600, y: 50)]
        e.drawBranch(.freehand, from: "a", points: samples)
        #expect(e.document.file == original && e.draft != nil)
        let proposal = try #require(e.current)
        #expect(proposal.guides.count == 1 && proposal.parent == "a")
        e.cancel()
        #expect(e.document.file == original && !history.canUndo)
        e.drawBranch(.box, from: "a", points: samples)
        history.beginUndoGrouping()
        e.commit("Check")
        history.endUndoGrouping()
        #expect(e.current?.kind == .box && e.current?.guides.isEmpty == true)
        history.undo()
        e.synchronize()
        #expect(e.document.file == original)
        e.drawBranch(.branch, from: "a", points: [.zero, .zero])
        #expect(e.draft == nil)
    }

    @Test func boundaryAndRelationship() throws {
        let e = try makeEditor()
        e.select("b", extending: true)
        e.addRelationship()
        let route = try #require(e.selectedConnection)
        #expect(route.from == "a" && route.to == "b")
        #expect(e.inspector)
        e.changeConnection("Add Caption") { $0.title = "Applies" }
        try e.apply(.link(route.id), to: CGPoint(x: 490, y: 100))
        #expect(e.selectedConnection?.points == [CGPoint(x: 490, y: 100)])
        #expect(e.selectedConnection?.title == "Applies")
        e.select("a")
        #expect(e.annotation == nil)
        e.addBoundary()
        let group = try #require(e.selectedBoundary)
        e.changeBoundary("Change Boundary") { $0.shape = .ellipse }
        e.toggleMember("b")
        #expect(e.selectedBoundary?.members == ["a", "b"])
        e.toggleMember("a")
        e.toggleMember("b")
        #expect(e.selectedBoundary?.members == ["b"])
        let saved = e.document.file
        #expect(try NativePackage.decode(MapDocument.package(saved)) == saved)
        e.delete()
        #expect(e.document.file.map.boundaries.isEmpty && e.annotation == nil)
        e.inspect(.connection(route.id))
        e.delete()
        #expect(e.document.file.map.connections.isEmpty && e.annotation == nil)
        e.inspect(.boundary(group.id))
        #expect(e.annotation == nil)
    }

    @Test func handlePreviewAndRevision() throws {
        let e = try makeEditor()
        let original = e.document.file
        let revision = e.document.revision
        let points = e.handles
        #expect(points.isEmpty)
        e.tool = .reshape
        let tip = try #require(e.handles.first(where: { $0.edit == .tip("a") }))
        let destination = tip.position.offset(by: CGSize(width: 16, height: 30))
        let preview = try e.proposed(tip.edit, to: destination)
        #expect(preview.map.idea("a")?.position == destination)
        #expect(preview.map.idea("c") == original.map.idea("c"))
        #expect(e.document.file == original)
        e.commitHandle(tip.edit, to: destination, revision: revision)
        #expect(e.document.file == preview)
        e.commitHandle(tip.edit, to: .zero, revision: revision)
        #expect(e.document.file == preview)
        try e.apply(.guide("a", 0), to: CGPoint(x: 150, y: 85))
        #expect(e.current?.guides.first == CGPoint(x: 150, y: 85))
        let originalLabel = try #require(e.scene?.labelBounds["a"]?.center)
        try e.apply(.caption("a"), to: originalLabel.offset(by: CGSize(width: 6, height: -24)))
        #expect(e.current?.labelOffset == CGPoint(x: 6, y: -24))
        e.resetShape()
        #expect(e.current?.guides.isEmpty == true && e.current?.labelOffset == nil)
        e.select("r")
        try e.apply(.size("r"), to: CGPoint(x: 130, y: 70))
        #expect(e.current?.size == CGSize(width: 260, height: 140))
    }
}

extension EditorSession {
    fileprivate func apply(_ change: HandleEdit, to point: CGPoint) throws {
        let expected = try proposed(change, to: point)
        commitHandle(change, to: point, revision: document.revision)
        #expect(document.file == expected)
    }
}
