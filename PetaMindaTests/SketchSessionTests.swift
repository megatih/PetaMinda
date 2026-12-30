import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
struct SketchSessionTests {
    @Test func gesturesAndDrafts() throws {
        let editor = EditorSession(document: MapDocument(MapFile(map: MindMap(id: "r"))))
        editor.startSketch()
        let pad = try #require(editor.sketch)
        let a = CGPoint(x: 75, y: 70), b = CGPoint(x: 195, y: 160), c = CGPoint(x: 98, y: 290)
        pad.begin(at: a)
        pad.drag(to: b)
        #expect(pad.preview.marks.count == 1 && pad.history.current.marks.isEmpty)
        pad.cancelStroke()
        #expect(pad.preview.marks.isEmpty)
        pad.choose(.ellipse)
        pad.begin(at: a)
        pad.end(at: b)
        pad.choose(.polygon)
        for p in [a, b, c] { pad.begin(at: p); pad.end(at: p) }
        pad.closePolygon()
        #expect(pad.history.current.marks.count == 2)
        pad.choose(.text)
        pad.text = "Notes"
        pad.begin(at: c); pad.end(at: c)
        pad.choose(.select)
        pad.begin(at: c)
        pad.end(at: c.offset(by: CGSize(width: 25, height: 8)))
        #expect(pad.selected?.points[0].x == c.x + 25)
        pad.paint.bold = true
        pad.applyStyle()
        #expect(pad.selected?.paint.bold == true)
        pad.reorder(-1)
        #expect(pad.history.current.marks[1].tool == .text)
        pad.delete()
        pad.undo()
        pad.redo()
        #expect(pad.history.current.marks.count == 2)
        let data = try MapImage.encode(try #require(MapMarker.alarm.image(side: 32)))
        try pad.place(data)
        #expect(pad.history.current.marks.last?.tool == .image)
        #expect(throws: LocalIssue.invalidMedia) { try pad.place(Data()) }
        #expect(editor.document.revision == 0)
        editor.commit(pad)
        #expect(editor.document.revision == 1 && editor.sketch == nil)
        let inserted = try #require(editor.selectedPicture)
        let saved = try NativePackage.decode(MapDocument.package(editor.document.file))
        let next = EditorSession(document: MapDocument(saved))
        next.startSketch(inserted)
        let reopened = try #require(next.sketch)
        #expect(reopened.history.current == pad.history.current)
        reopened.clear()
        #expect(reopened.history.canUndo)
        reopened.undo()
        next.commit(reopened)
        #expect(next.document.file.map.pictures.count == 1)
    }

    @Test func staleAndMalformed() throws {
        let editor = EditorSession(document: MapDocument())
        editor.startSketch()
        let pad = try #require(editor.sketch)
        pad.begin(at: .zero)
        pad.end(at: CGPoint(x: 100, y: 100))
        editor.edit("Concurrent change") { $0.map.ideas[0].title = "New name" }
        editor.commit(pad)
        #expect(editor.document.file.map.pictures.isEmpty && pad.issue != nil)
        editor.sketch = nil
        editor.startSketch(MindaCore.Picture(owner: nil, key: "?", frame: .zero))
        #expect(editor.issue != nil && editor.sketch == nil)
    }
}
