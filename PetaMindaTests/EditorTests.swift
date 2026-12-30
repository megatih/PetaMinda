import SwiftUI
import Foundation
import MindaCore
import MindaGeometry
import MindaFiles
import MindaRender
import Testing
import UniformTypeIdentifiers
@testable import PetaMinda

@MainActor
struct EditorTests {
    @Test func chooserSupportsPreferredTypes() throws {
        for ext in ["imx", "imtx"] {
            let type = try #require(UTType(filenameExtension: ext))
            #expect(ExchangeDocument.readableContentTypes.contains(type))
            #expect(!MapDocument.writableContentTypes.contains(type))
        }
    }

    @Test func draftCancellationAndCommit() throws {
        let document = MapDocument()
        let editor = EditorSession(document: document)
        let original = document.file
        let history = UndoManager()
        history.groupsByEvent = false
        editor.undo = history
        let root = try #require(editor.primary)
        editor.insert()
        #expect(editor.displayFile.map.ideas.count == 2)
        #expect(document.file == original)
        editor.cancel()
        #expect(editor.displayFile == original && !history.canUndo)
        #expect(editor.primary == root)
        history.beginUndoGrouping()
        editor.insert(kind: .box)
        editor.commit("都市の森")
        history.endUndoGrouping()
        let child = try #require(editor.current)
        #expect(child.parent == root && child.title == "都市の森" && child.kind == .box)
        #expect(history.undoActionName == "Add Box")
        history.undo()
        editor.synchronize()
        #expect(editor.primary == root && document.file == original)
        history.redo()
        editor.synchronize()
        #expect(document.file.map.idea(child.id) == child)
        editor.undo = nil
        editor.select(child.id)
        editor.rename()
        editor.commit("Canopy")
        editor.insert(peer: true)
        editor.commit("Streets")
        #expect(editor.current?.parent == root)
        editor.select(child.id, extending: true)
        #expect(editor.selection.count == 2)
        editor.move(by: CGSize(width: 11, height: -9))
        #expect(document.file.map.idea(child.id)?.position.x == child.position.x + 11)
        editor.delete()
        #expect(document.file == original)
        #expect(!editor.canDelete)
    }

    @Test func invalidationAndViewport() throws {
        let doc = MapDocument()
        let editor = EditorSession(document: doc)
        editor.resize(CGSize(width: 900, height: 650))
        let original = editor.camera
        editor.zoom(1.4)
        #expect(editor.camera.scale > original.scale)
        editor.fit()
        #expect(editor.camera == original && doc.revision == 0)
        editor.insert()
        try doc.edit("External Change", undo: nil) { $0.map.ideas[0].title = "New" }
        editor.commit("Stale")
        #expect(doc.file.map.ideas.count == 1)
        #expect(doc.file.map.title == "New")
        #expect(editor.draft == nil)
        editor.insert()
        editor.commit("First")
        editor.navigate(.left)
        #expect(editor.current?.title == "New")
        editor.navigate(.right)
        #expect(editor.current?.title == "First")
        editor.rename()
        editor.cancel()
        #expect(editor.current?.title == "First")
    }

    @Test func editableExchangeAndNativeCopy() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let path = directory.appending(path: "test.imx")
        let native = directory.appending(path: "test.petaminda")
        let png = try MapScene(MapFile()).png(size: CGSize(width: 100, height: 80))
        let source = try MapArchive.pack([
            "data.xml": Data(
                #"""
                <mmGraphModel><root><mxCell id="0"/><mxCell id="1" parent="0"/>
                <floatingIdea id="2" parent="1"><properties><property key="com.thinkbuzan.gaia.cell.text">研究</property></properties>
                <mxGeometry x="2" y="3" width="120" height="70"/></floatingIdea>
                <image id="3" parent="1" style="image=11"><mxGeometry x="124" y="0" width="95" height="64"/></image>
                </root></mmGraphModel>
                """#.utf8),
            "mapmeta.xml": Data(#"<MapMeta MindMapModelVersion="6.0.0"/>"#.utf8),
            "data/11": png,
            "thumbnail.png": png,
        ])
        try source.write(to: path)
        let exchange = try ExchangeContent.read(Data(contentsOf: path), type: .imxMap)
        guard case .map(let file) = exchange else { Issue.record("Missing map"); return }
        #expect(file.map.title == "研究")
        let tile = try await CatalogPreview.preview(source)
        let opening = try MapPreview(file)
        #expect(tile.width == Int(opening.size.width) && tile.height == Int(opening.size.height))
        #expect(try MapImage.encode(tile) == opening.png())
        #expect(tile.width != 100)
        let doc = MapDocument(file)
        let editor = EditorSession(document: doc)
        editor.rename()
        editor.commit("研究計画")
        let snapshot = try await doc.snapshot(contentType: .petaMinda)
        guard case .plain(let changed) = snapshot else { Issue.record("Unexpected protection"); return }
        let wrapper = try snapshot.wrapper()
        let saved = try #require(wrapper.fileWrappers?["Preview.png"]?.regularFileContents)
        #expect(try saved == MapPreview(changed).png())
        #expect(try saved != opening.png())
        let blank = MapFile()
        let fresh = try MapDocument.package(blank)
        #expect(try fresh.fileWrappers?["Preview.png"]?.regularFileContents == MapScene(blank).png())
        try wrapper.write(to: native, options: .atomic, originalContentsURL: nil)
        let read = try NativePackage.decode(FileWrapper(url: native))
        #expect(read == changed && read.map.title == "研究計画")
        #expect(read.resources["data/11"] == png)
        #expect(try Data(contentsOf: path) == source)
        let collection = try MapArchive.pack(["Research/Tree.imx": source])
        guard case .catalog(let entries) = try ExchangeContent.read(collection, type: .imtxTemplates) else {
            Issue.record("Missing catalog"); return
        }
        #expect(entries.count == 1 && entries[0].title == "Tree")
        #expect(throws: (any Error).self) { try ExchangeContent.read(source, type: .imtxTemplates) }
        #expect(throws: (any Error).self) { try ExchangeContent.read(Data(), type: .imxMap) }
    }
}
