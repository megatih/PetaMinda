import AppKit
import MindaCore
import MindaExamples
import MindaFiles
import Testing
@testable import PetaMinda

@MainActor struct ExampleBrowserTests {
    @Test func searchAndSelection() throws {
        let catalog = try ExampleCatalog.bundled()
        var picker = ExampleSelection()
        let all = picker.results(catalog)
        #expect(all.count == 60 && picker.current(all)?.id == "spm")
        for field in ExampleField.allCases {
            picker.scope = .field(field)
            let results = picker.results(catalog)
            #expect(results.count == 5 && results.allSatisfy { $0.field == field })
            for topic in results {
                picker.query = topic.title.uppercased()
                #expect(picker.results(catalog).contains { $0.id == topic.id })
                picker.id = topic.id
                #expect(picker.current(picker.results(catalog))?.id == topic.id)
                picker.query = ""
            }
        }
        picker.reset()
        picker.workspace = "Project Management"
        picker.feature = "Worksheet"
        picker.purpose = all.first { $0.id == "yearbook" }?.use
        #expect(Set(picker.results(catalog).map(\.id)) == ["yearbook", "fieldTrip", "esports"])
        picker.query = "yearbook"
        #expect(picker.results(catalog).map(\.id) == ["yearbook"])
        picker.reset()
        #expect(picker.filterCount == 0)
        picker.scope = .featured
        #expect(picker.results(catalog).count == 12)
        picker.scope = .slides
        #expect(picker.results(catalog).count == 18)
        picker.scope = .worksheets
        #expect(picker.results(catalog).count == 15)
        picker.scope = .schedule
        #expect(picker.results(catalog).allSatisfy { $0.taskCount > 0 })
        picker.query = "nonexistent item"
        #expect(picker.current(picker.results(catalog)) == nil)
        picker.reset()
        #expect(picker.results(catalog).count == 60)
        picker.id = "spm"
        picker.query = "macbeth"
        #expect(picker.current(picker.results(catalog))?.id != "spm")
    }

    @Test func liveImages() async throws {
        let catalog = try ExampleCatalog.bundled()
        let topic = try #require(catalog.topics.first)
        let worker = ExampleThumbnails()
        let request = Task { try await worker.thumbnail(for: topic) }
        request.cancel()
        await #expect(throws: CancellationError.self) { try await request.value }
        let small = try await worker.thumbnail(for: topic)
        let again = try await worker.thumbnail(for: topic)
        #expect(small === again && small.width == 256)
        let full = try await ExampleProof.render(topic)
        #expect(full.illustration.width > 500 && full.map.width > small.width * 5)
        #expect(full.paperSize.width * 2 == CGFloat(full.map.width))
        let copy = try await ExampleProof.copy(topic)
        #expect(throws: MapError.self) { try ExampleProof(file: MapFile(map: MindMap())) }
        #expect(copy.map.metadata["example"] == topic.id)
    }

    @Test func previewViewport() async throws {
        let topic = try #require(ExampleCatalog.bundled().topics.first { $0.id == "coaster" })
        let proof = try await ExampleProof.render(topic)
        let preview = ExampleScrollView(frame: CGRect(x: 0, y: 0, width: 740, height: 450))
        preview.display(proof, topic: topic)
        preview.layoutSubtreeIfNeeded()
        let zoom = ExampleZoom()
        zoom.view = preview
        #expect(preview.backgroundColor != .white)
        #expect(preview.contentView.bounds.size.width + 1 >= proof.paperSize.width)
        #expect(preview.contentView.bounds.size.height + 1 >= proof.paperSize.height)
        zoom.actual()
        #expect(abs(preview.magnification - 1) < 0.01)
        zoom.multiply(2)
        #expect(abs(preview.magnification - 2) < 0.01)
        zoom.fit()
        let first = preview.magnification
        preview.setFrameSize(CGSize(width: 310, height: 155))
        preview.layoutSubtreeIfNeeded()
        #expect(preview.magnification < first && preview.magnification == preview.minMagnification)
        #expect(preview.contentView.bounds.size.width + 1 >= proof.paperSize.width)
        #expect(preview.contentView.bounds.size.height + 1 >= proof.paperSize.height)
    }

    @Test func editEveryCopy() async throws {
        let catalog = try ExampleCatalog.bundled()
        for topic in catalog.topics {
            let original = try await ExampleProof.copy(topic)
            try autoreleasepool {
                let document = MapDocument(original)
                let editor = EditorSession(document: document)
                let undo = UndoManager()
                undo.groupsByEvent = false
                editor.undo = undo
                let root = try #require(original.map.ideas.first?.id)
                editor.select(root)
                editor.insert()
                editor.cancel()
                #expect(document.file == original && !undo.canUndo)
                undo.beginUndoGrouping()
                editor.insert()
                editor.commit("One more question")
                undo.endUndoGrouping()
                let edited = document.file
                #expect(edited.map.ideas.count == topic.branchCount + 2)
                #expect(editor.current?.title == "One more question" && editor.issue == nil)
                #expect(try NativePackage.decode(MapDocument.package(edited)) == edited)
                undo.undo()
                editor.synchronize()
                #expect(document.file == original)
                #expect(try NativePackage.decode(MapDocument.package(document.file)) == original)
                undo.removeAllActions()
            }
        }
    }
}
