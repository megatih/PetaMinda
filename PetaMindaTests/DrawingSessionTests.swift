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
