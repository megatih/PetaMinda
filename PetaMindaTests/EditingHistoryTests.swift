import AppKit
import Foundation
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
struct EditingHistoryTests {
    enum Adjustment: CaseIterable {
        case child, previous, following, boxed, insertAbove, insertBelow, floating, central, demote, promote,
            attach
        case detach, reorder, swap, convert, pin, unpin, hide, collapse, duplicate, delete, adopt, flow, grid
        case automatic, arrange, compact, align, distribute, translate, nudge, layer, bend, endpoint
        case boundary, connection, removeBoundary, removeConnection, color, membership, route, caption
    }

    @Test(arguments: Adjustment.allCases)
    func singleUndoAndDiskRecovery(_ action: Adjustment) throws {
        var map = MindMap(title: "Observatory", id: "r")
        map.ideas += [
            Idea(id: "a", parent: "r", title: "Team", position: CGPoint(x: 345, y: -50)),
            Idea(id: "b", parent: "r", title: "Budget", position: CGPoint(x: -295, y: 80)),
            Idea(id: "c", parent: "r", title: "Agenda", position: CGPoint(x: 288, y: 99)),
            Idea(id: "d", parent: "a", title: "Presenter", position: CGPoint(x: 502, y: -42)),
        ]
        if action == .unpin { try map.pin(["a"], in: .selection, state: true) }
        let annotation: MapAnnotation?
        switch action {
        case .removeBoundary, .color, .membership: annotation = .boundary(try map.enclose(["a"]))
        case .removeConnection, .caption, .route: annotation = .connection(try map.connect("a", to: "b"))
        default: annotation = nil
        }
        let file = MapFile(map: map)
        let editor = EditorSession(document: MapDocument(file))
        let history = UndoManager()
        history.groupsByEvent = false
        editor.undo = history
        editor.select("a")
        if let annotation { editor.inspect(annotation) }
        history.beginUndoGrouping()
        switch action {
        case .child: editor.insert()
        case .previous: editor.insert(.preceding)
        case .following: editor.insert(.following)
        case .boxed: editor.insert(kind: .box)
        case .insertAbove: editor.insert(.above)
        case .insertBelow: editor.insert(.below)
        case .floating: editor.createRoot(.floating)
        case .central: editor.createRoot(.central)
        case .demote: editor.select("c"); editor.indent(out: false)
        case .promote: editor.select("d"); editor.indent(out: true)
        case .attach: editor.setSelection(["a", "b"]); editor.attachToPrimary()
        case .detach: editor.detach()
        case .reorder: editor.reorder(1)
        case .swap: editor.setSelection(["a", "b"]); editor.swap()
        case .convert: editor.convert(.box)
        case .pin: editor.pin(true, scope: .ancestry)
        case .unpin: editor.unpinAll()
        case .hide: editor.hideSelection()
        case .collapse: editor.fold()
        case .duplicate: editor.duplicate()
        case .delete: editor.delete()
        case .adopt: editor.deleteKeepingChildren()
        case .flow: editor.addFlow(.terminal)
        case .grid: editor.configureArrangement("Grid") { $0.snap = true }
        case .automatic: editor.configureArrangement("Layout") { $0.automatic = true }
        case .arrange: editor.arrange()
        case .compact: editor.configureArrangement("Compact") { $0.compact = true }
        case .align: editor.setSelection(["a", "b", "c"]); editor.align(.top)
        case .distribute: editor.setSelection(["a", "b", "c"]); editor.align(.vertical)
        case .translate: editor.move(by: CGSize(width: 8, height: 80))
        case .nudge: editor.nudge(.down, by: 10)
        case .layer: editor.raise(by: 1)
        case .bend: editor.addGuide()
        case .endpoint: editor.commitHandle(.tip("a"), to: CGPoint(x: 389, y: -63), revision: 0)
        case .boundary: editor.addBoundary()
        case .connection: editor.setSelection(["a", "b"]); editor.addRelationship()
        case .removeBoundary, .removeConnection: editor.delete()
        case .color: editor.changeBoundary("Color") { $0.fill = "#A83546" }
        case .membership: editor.toggleMember("c")
        case .route: editor.changeConnection("Route") { $0.paint.route = .orthogonal }
        case .caption: editor.changeConnection("Caption") { $0.title = "Includes" }
        }
        if editor.draft != nil { editor.commit("Galaxy") }
        history.endUndoGrouping()
        let updated = editor.document.file
        try #require(editor.issue == nil && file != updated)
        #expect(history.canUndo && !history.undoActionName.isEmpty)
        #expect(try NativePackage.decode(MapDocument.package(updated)) == updated)
        history.undo()
        editor.synchronize()
        #expect(editor.document.file == file && !history.canUndo)
        history.redo()
        editor.synchronize()
        #expect(editor.document.file == updated && !history.canRedo)
    }
}
