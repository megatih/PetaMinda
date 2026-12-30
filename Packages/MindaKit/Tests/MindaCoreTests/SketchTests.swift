import Foundation
import MindaCore
import Testing

struct SketchTests {
    @Test func historyAndReopening() throws {
        var history = try SketchDraft(Sketch())
        let stroke = SketchMark(.pencil, points: [CGPoint(x: 40, y: 40), CGPoint(x: 80, y: 70)])
        try history.apply { $0.marks.append(stroke) }
        #expect(history.canUndo && !history.canRedo)
        var moved = stroke
        moved.move(by: CGSize(width: 5, height: 8))
        try history.apply { $0.marks[0] = moved }
        #expect(history.current.marks[0].points[0] == CGPoint(x: 45, y: 48))
        history.undo()
        #expect(history.current.marks == [stroke])
        history.redo()
        #expect(history.current.marks == [moved])
        history.undo()
        try history.apply { $0.marks = [] }
        #expect(!history.canRedo)
        history.undo()
        let data = try history.current.encoded()
        #expect(try Sketch.read(data) == history.current)
        var map = MapFile(map: MindMap(id: "a"))
        let id = try map.saveDrawing(
            .sketch, source: data, render: Data([1]), size: history.current.size, placement: .attached("a"))
        let picture = try #require(map.map.picture(id))
        #expect(picture.sourceType == .sketch)
        #expect(map.resources.count == 2)
        #expect(try Sketch.read(map.source(for: picture)) == history.current)
        let fragment = try MapFragment.decode(MapFragment(map, ids: ["a"]).encoded())
        #expect(fragment.resources == map.resources)
        let edit = try map.edited { file in
            try file.saveDrawing(
                .sketch, source: data, render: Data([2]), size: history.current.size, placement: .replace(id))
        }
        #expect(edit.map.pictures[0].id == id)
        #expect(edit.resources.count == 2)
        #expect(edit.resources[picture.key] == nil)
        #expect(try edit.edited { try $0.map.deletePicture(id) }.resources.isEmpty)
    }

    @Test func validationDoesNotMutateHistory() throws {
        var draft = try SketchDraft(Sketch())
        try draft.apply { _ in }
        draft.undo()
        draft.redo()
        #expect(!draft.canUndo && !draft.canRedo)
        #expect(throws: MapError.invalidFile) { try Sketch.read(Data([0])) }
        #expect(throws: MapError.invalidGraph) { try draft.apply { $0.size = .zero } }
        for tool: SketchTool in [.polygon, .line, .image, .text, .ellipse, .rectangle, .select] {
            #expect(throws: MapError.invalidGraph) {
                try draft.apply { $0.marks.append(SketchMark(tool, points: [.zero])) }
            }
        }
        var mark = SketchMark(.pencil, points: [.zero])
        mark.paint.opacity = 1.1
        #expect(throws: MapError.invalidGraph) { try draft.apply { $0.marks.append(mark) } }
        mark.paint.opacity = 1
        #expect(throws: MapError.invalidGraph) { try draft.apply { $0.marks += [mark, mark] } }
        #expect(!draft.canUndo && draft.current.marks.isEmpty)
        var file = MapFile()
        let picture = Picture(owner: nil, key: "missing", frame: .zero)
        #expect(throws: MapError.missingResource) { try file.source(for: picture) }
        #expect(throws: MapError.invalidFile) {
            try file.saveDrawing(
                .sketch, source: Data(), render: Data([1]), size: CGSize(width: 1, height: 1),
                placement: .floating(.zero))
        }
    }
}
