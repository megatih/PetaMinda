import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
struct PictureSessionTests {
    @Test func insertDragResizeUndoAndRemove() throws {
        let session = EditorSession(document: MapDocument(MapFile(map: MindMap(id: "root"))))
        let art = try MapImage.encode(try #require(MapMarker.chart.image(side: 90)))
        let position = CGPoint(x: 234, y: 10)
        let undo = UndoManager()
        undo.groupsByEvent = false
        session.undo = undo
        undo.beginUndoGrouping()
        try session.placeImage(art, as: .floating(position))
        undo.endUndoGrouping()
        let image = try #require(session.selectedPicture)
        #expect(session.canDelete && !session.canStructure)
        #expect(session.scene?.picture(at: position) == image.id)
        var drag = DirectGesture(.picture(image.id, .move), at: position, editor: session)
        let destination = CGPoint(x: 300, y: 140)
        try drag.update(session.camera.view(destination), editor: session)
        #expect(drag.preview?.picture(at: destination) == image.id)
        #expect(session.selectedPicture == image)
        undo.beginUndoGrouping()
        drag.finish(session)
        undo.endUndoGrouping()
        #expect(session.selectedPicture?.frame.center == destination)
        undo.undo()
        session.synchronize()
        #expect(session.selectedPicture == image)
        let corner = CGPoint(x: image.frame.maxX, y: image.frame.maxY)
        var stretch = DirectGesture(.picture(image.id, .resize), at: corner, editor: session)
        try stretch.update(session.camera.view(corner.offset(by: CGSize(width: 45, height: 45))), editor: session)
        undo.beginUndoGrouping()
        stretch.finish(session)
        undo.endUndoGrouping()
        #expect(session.selectedPicture?.frame.width == 180)
        #expect(session.selectedPicture?.frame.center == position)
        let top = CGPoint(x: position.x, y: position.y - 100)
        var spin = DirectGesture(.picture(image.id, .rotate), at: top, editor: session)
        try spin.update(session.camera.view(CGPoint(x: position.x + 100, y: position.y)), editor: session)
        undo.beginUndoGrouping()
        spin.finish(session)
        undo.endUndoGrouping()
        #expect(abs((session.selectedPicture?.rotation ?? 0) - 90) < 0.001)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        #expect(session.copy(to: board))
        #expect(board.data(forType: .png) != nil)
        undo.beginUndoGrouping()
        session.delete()
        undo.endUndoGrouping()
        #expect(session.document.file.resources.isEmpty)
        #expect(session.document.file.map.ideas.count == 1)
        undo.beginUndoGrouping()
        session.paste(from: board)
        undo.endUndoGrouping()
        #expect(session.document.file.map.pictures.count == 1)
        let saved = try MapDocument.package(session.document.file)
        #expect(try NativePackage.decode(saved) == session.document.file)
    }

    @Test func imageFailuresAndEditing() throws {
        let editor = EditorSession(document: MapDocument(MapFile(map: MindMap(id: "r"))))
        let file = editor.document.file
        #expect(throws: LocalIssue.invalidMedia) { try editor.placeImage(Data([9]), as: .attached("r")) }
        #expect(editor.document.file == file)
        let art = try MapImage.encode(try #require(MapMarker.star.image(side: 48)))
        try editor.placeImage(art, as: .attached("r"))
        let picture = try #require(editor.selectedPicture)
        editor.adjustPicture("Caption") { $0.caption = "Observation" }
        let label = try #require(editor.scene?.pictureCaptions[picture.id])
        let owner = try #require(editor.scene?.regions["r"])
        #expect(!label.intersects(owner))
        let rect = try #require(editor.scene?.pictureBounds[picture.id])
        let grip = PictureGrip(area: rect, caption: label)
        #expect(!label.insetBy(dx: -6, dy: -6).contains(grip.end))
        editor.adjustPicture("Rotation") { $0.rotation = 14 }
        #expect(editor.selectedPicture?.caption == "Observation")
        editor.select("r")
        #expect(editor.selectedPicture == nil)
        editor.selectPicture(picture.id)
        #expect(editor.selectedPicture?.rotation == 14)
        editor.selectPicture("invalid")
        #expect(editor.selectedPicture?.id == picture.id)
        editor.useTool(.marquee)
        #expect(editor.selectedPicture == nil)
        editor.showContent(.icons)
        #expect(editor.contentTool == .icons)
    }
}
