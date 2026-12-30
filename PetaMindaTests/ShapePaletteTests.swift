import CoreGraphics
import Foundation
import CoreTransferable
import UniformTypeIdentifiers
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
struct ShapePaletteTests {
    private func fresh() -> EditorSession {
        let root = EditorSession(document: MapDocument(MapFile(map: MindMap(title: "Place", id: "r"))))
        root.resize(CGSize(width: 850, height: 525))
        return root
    }

    @Test func placementAndUndo() throws {
        let e = fresh()
        e.configureArrangement("Snap") {
            $0.snap = true; $0.grid = 20
        }
        e.zoom(1.7)
        e.pan(CGSize(width: 48, height: 31))
        let initial = e.document.file
        let ticket = e.stencilTransfer(.flow(.decision))
        let location = e.camera.view(CGPoint(x: 153, y: 52))
        let history = UndoManager()
        history.groupsByEvent = false
        e.undo = history
        history.beginUndoGrouping()
        #expect(e.dropStencil(ticket, at: location))
        history.endUndoGrouping()
        let item = try #require(e.current)
        #expect(item.kind == .flow && item.flowSymbol == .decision)
        #expect(item.position == CGPoint(x: 160, y: 60))
        #expect(!e.dropStencil(ticket, at: location))
        #expect(e.document.file.map.ideas.count == 2)
        history.undo()
        e.synchronize()
        #expect(e.document.file == initial)
        e.undo = nil
    }

    @Test func noCameraJumpOnDrop() throws {
        for stencil in [Stencil.floating, .center, .flow(.decision)] {
            let editor = fresh()
            #expect(editor.fitting)
            let camera = editor.camera
            let root = try #require(editor.current)
            let point = CGPoint(x: 646, y: 147)
            #expect(editor.dropStencil(editor.stencilTransfer(stencil), at: point))
            let placed = try #require(editor.current)
            #expect(editor.camera.view(placed.position) == point)
            #expect(editor.camera.view(root.position) == camera.view(root.position))
            if editor.draft != nil {
                editor.cancel()
                #expect(editor.fitting && editor.current?.id == root.id)
            }
        }
    }

    @Test func textAndSafety() throws {
        let e = fresh()
        let map = e.document.file
        let point = e.camera.view(CGPoint(x: -170, y: -110))
        let item = e.stencilTransfer(.floating)
        #expect(!fresh().dropStencil(item, at: point))
        #expect(!e.dropStencil(item, at: CGPoint(x: CGFloat.infinity, y: 15)))
        #expect(!e.dropStencil(item, at: CGPoint(x: -10, y: -1)))
        #expect(e.document.file == map)
        #expect(e.dropStencil(item, at: point))
        #expect(e.draft != nil && e.current?.kind == .floating)
        #expect(!e.dropStencil(item, at: point))
        e.cancel()
        #expect(e.document.file == map)
        e.insertStencil(.center)
        e.commit("Another")
        #expect(e.current?.kind == .central && e.current?.title == "Another")
        #expect(e.document.file.map.ideas.count == 2)
    }

    @Test func sharedDropDestination() async throws {
        let e = fresh()
        let type = StencilTransfer.type
        #expect(!StencilTransfer.exportedContentTypes().contains(type))
        #expect(StencilTransfer.exportedContentTypes(visibility: .ownProcess).contains(type))
        #expect(MapDrop.importedContentTypes().contains(.fileURL))
        let url = URL.temporaryDirectory.appending(path: "Local chart.png")
        let drop = try await MapDrop(importing: url.exported(as: .fileURL), contentType: .fileURL)
        guard case .url(let image) = drop else {
            Issue.record("The canvas needs to accept image files as well as shape transfers.")
            return
        }
        #expect(image.isFileURL && image.path == url.path)
        let data = try MapImage.encode(try #require(MapMarker.chart.image(side: 90)))
        try e.dropImage(data, at: .zero, target: "r")
        #expect(e.document.file.map.pictures.count == 1)
        let original = e.document.file
        #expect(throws: (any Error).self) { try e.dropImage(Data([1]), at: .zero, target: "r") }
        #expect(e.document.file == original)
    }

    @Test func limitedValues() throws {
        let e = fresh()
        #expect(Stencil.allCases.count == 13)
        for stencil in Stencil.allCases {
            let ticket = e.stencilTransfer(stencil)
            let encoded = try JSONEncoder().encode(ticket)
            #expect(try StencilTransfer.decode(encoded) == ticket)
            #expect(!stencil.title.isEmpty)
            if case .flow(let value) = stencil {
                e.insertStencil(stencil)
                #expect(e.current?.flowSymbol == value)
            }
        }
        for data in [Data(), Data(repeating: 0, count: 513), Data("hello".utf8)] {
            #expect(throws: (any Error).self) { try StencilTransfer.decode(data) }
        }
    }
}
