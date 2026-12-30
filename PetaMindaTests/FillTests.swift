import AppKit
import MindaCore
import Testing
@testable import PetaMinda

@MainActor
struct FillTests {
    @Test func directAndCopiedFills() throws {
        var map = MindMap(title: "Fill", id: "r")
        let open = try map.add(to: "r")
        let target = try map.add(to: "r", kind: .box, title: "Box")
        let text = try map.addRoot(kind: .floating, title: "Floating", at: CGPoint(x: 12, y: 347))
        let shape = try map.addFlow(.decision, at: CGPoint(x: 355, y: 178))
        try map.modify(shape) { $0.style.layer = 7 }
        let editor = EditorSession(document: MapDocument(MapFile(map: map)))
        editor.select(open)
        editor.select(target, extending: true)
        editor.select(text, extending: true)
        editor.setFill("#EACC11")
        #expect(editor.current?.effectiveFill == 1)
        editor.setFillOpacity(35)
        let before = editor.document.file.map
        #expect(before.idea(text)?.effectiveFill == 0.35 && before.idea(target)?.effectiveFill == 0.35)
        #expect(before.idea(open) == map.idea(open))
        editor.setFillOpacity(101)
        editor.setFillOpacity(.nan)
        #expect(editor.document.file.map == before)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        editor.select(target)
        #expect(editor.copy(to: board))
        editor.select(shape)
        editor.paste(from: board, mode: .style)
        #expect(editor.current?.effectiveFill == 0.35)
        #expect(editor.current?.flowSymbol == .decision && editor.current?.style.layer == 7)
        #expect(
            editor.current?.title == map.idea(shape)?.title
                && editor.current?.position == map.idea(shape)?.position)
        var image = Idea(id: "i", title: "Art")
        image.imageKey = "data/image.png"
        #expect(!image.acceptsFill && image.effectiveFill == 0)
    }
}
