import Foundation
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
struct TableSessionTests {
    @Test func editAndRecover() throws {
        let session = EditorSession(document: MapDocument(MapFile(map: MindMap(id: "r"))))
        session.startTable()
        let grid = try #require(session.table)
        grid.input = "Buses"
        grid.select(CellAddress(1, 0))
        grid.input = "3"
        grid.select(CellAddress(1, 1))
        grid.input = "=A2*2"
        grid.enter()
        #expect(grid.values[1][1] == "6")
        grid.style { $0.bold = true }
        grid.structure(.insertColumn)
        #expect(grid.sheet.columns == 5)
        grid.undo()
        #expect(grid.sheet.columns == 4)
        grid.redo()
        #expect(grid.sheet.columns == 5)
        grid.appendSheet()
        grid.input = "Trams"
        grid.useSheet(0)
        #expect(grid.book.sheets.count == 2)
        grid.rename("Buses")
        #expect(grid.sheet.name == "Buses")
        grid.select(CellAddress(2, 0))
        grid.paste("5\t7\n3\t4")
        #expect(grid.sheet[3, 1] == "4")
        #expect(session.document.revision == 0)
        session.commit(grid)
        let image = try #require(session.selectedPicture)
        #expect(image.sourceType == .table)
        let file = try NativePackage.decode(MapDocument.package(session.document.file))
        #expect(try file.table(for: image) == grid.book)
        session.startTable(image)
        let copy = try #require(session.table)
        copy.select(CellAddress(0, 0))
        copy.input = "Roads"
        session.commit(copy)
        #expect(session.document.file.resources.count == 2)
        #expect(session.document.file.map.pictures.count == 1)
        let changed = try #require(session.selectedPicture)
        #expect(try session.document.file.table(for: changed).sheets[0][0, 0] == "Roads")
        session.startTable(image)
        #expect(session.table == nil && session.issue != nil)
    }
    @Test func importTextAndRejectInvalidWorkbook() throws {
        let session = EditorSession(document: MapDocument())
        session.startTable()
        let grid = try #require(session.table)
        try grid.load(Data("a,b\nc,d".utf8), extension: "csv")
        #expect(grid.sheet[1, 1] == "d")
        #expect(throws: (any Error).self) { try grid.load(Data([0, 1]), extension: "xls") }
        #expect(grid.sheet[0, 0] == "a")
        grid.deleteSheet()
        #expect(grid.book.sheets.count == 1)
        grid.appendSheet()
        grid.deleteSheet()
        #expect(grid.book.sheets.count == 1)
    }
}
