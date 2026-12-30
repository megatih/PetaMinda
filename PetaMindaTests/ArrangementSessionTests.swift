import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
struct ArrangementSessionTests {
    private func make() -> EditorSession {
        var map = MindMap(title: "Conference", id: "r")
        map.ideas += [
            Idea(id: "a", parent: "r", title: "Topic", position: CGPoint(x: 245, y: 0)),
            Idea(id: "b", parent: "r", title: "Date", position: CGPoint(x: 244, y: 0)),
            Idea(id: "c", parent: "r", title: "Venue", position: CGPoint(x: 240, y: 0)),
        ]
        let e = EditorSession(document: MapDocument(MapFile(map: map)))
        e.resize(CGSize(width: 880, height: 600))
        return e
    }

    @Test func temporaryCondense() throws {
        let e = make()
        e.arrange()
        e.select("a")
        e.setPosition(CGPoint(x: 830, y: -164))
        let history = UndoManager()
        history.groupsByEvent = false
        e.undo = history
        let initial = e.document.file
        history.beginUndoGrouping()
        e.arrange(selectionOnly: true, condensing: true)
        history.endUndoGrouping()
        let moved = try #require(e.current)
        #expect(moved.position.x < 830 && moved.position.y == -164)
        #expect(e.document.file.map.idea("b") == initial.map.idea("b"))
        #expect(e.document.file.map.arrangement == initial.map.arrangement)
        #expect(e.issue == nil && history.undoActionName == "Condense Selection")
        history.undo()
        e.synchronize()
        #expect(e.document.file == initial)
        e.undo = nil
        e.select("b")
        e.setPosition(moved.position)
        e.select("a")
        let crowded = e.document.file
        e.arrange(selectionOnly: true, condensing: true)
        #expect(e.document.file == crowded && e.issue?.contains("overlap") == true)
        e.issue = nil
        e.arrange(condensing: true)
        #expect(e.issue == nil && e.document.file.map.arrangement == initial.map.arrangement)
        #expect(e.document.file.map.idea("b")?.position != moved.position)
    }

    @Test func automaticLayoutAndHistory() throws {
        let e = make()
        let map = e.document.file
        e.select("a")
        e.editSelection("Pin") { $0.pinned = true }
        e.configureArrangement("Layout") { $0.automatic = true }
        let history = UndoManager()
        history.groupsByEvent = false
        e.undo = history
        let before = e.document.file
        history.beginUndoGrouping()
        e.insert()
        e.commit("A detailed road map for the session facilitators")
        history.endUndoGrouping()
        #expect(e.document.file.map.idea("a")?.position == map.map.idea("a")?.position)
        #expect(e.current!.position.x > 600)
        history.undo()
        e.synchronize()
        #expect(e.document.file == before)
        history.redo()
        e.synchronize()
        e.undo = nil
        let snapshot = e.document.file
        let revision = e.document.revision
        e.gridVisible.toggle()
        e.overview.toggle()
        e.showPins.toggle()
        e.showOrder.toggle()
        e.showFolds.toggle()
        e.center(on: CGPoint(x: 340, y: 12))
        #expect(e.document.revision == revision && e.document.file == snapshot)
        let center = e.camera.world(CGPoint(x: 440, y: 300))
        #expect(abs(center.x - 340) < 0.01 && abs(center.y - 12) < 0.01)
        #expect(e.issue == nil)
    }

    @Test func alignSnapNudgeAndChangeLayer() throws {
        let e = make()
        e.setSelection(["a", "b", "c"])
        e.align(.right)
        let frames = try #require(e.scene?.regions)
        #expect(abs(frames["a"]!.maxX - frames["c"]!.maxX) < 1)
        e.select("b")
        e.configureArrangement("Snap") {
            $0.snap = true; $0.grid = 20
        }
        let delta = e.snapped(CGSize(width: 34, height: 65))
        e.move(by: delta)
        #expect(e.current!.position.x.truncatingRemainder(dividingBy: 20) == 0)
        #expect(e.current!.position.y.truncatingRemainder(dividingBy: 20) == 0)
        let previous = e.current!.position
        e.nudge(.left, by: 1)
        #expect(e.current?.position == previous.offset(by: CGSize(width: -1, height: 0)))
        e.raise(by: 1)
        #expect(e.current?.style.layer == 1)
        e.arrange()
        #expect(e.document.file.map.idea("a")?.position != e.current?.position)
        e.select("b")
        e.addGuide()
        #expect(e.current?.guides.count == 1)
        e.deleteLastGuide()
        #expect(e.current?.guides.isEmpty == true && e.issue == nil)
        e.swapToward(.right)
        #expect(e.issue == nil)
    }

    @Test func precisePositionAndDimensions() throws {
        let editor = make()
        editor.select("a")
        editor.setPosition(CGPoint(x: -250.5, y: 72.125))
        #expect(editor.current?.position == CGPoint(x: -250.5, y: 72.125))
        editor.convert(.box)
        editor.setDimensions(CGSize(width: 165.5, height: 76.25))
        #expect(editor.current?.size == CGSize(width: 165.5, height: 76.25))
        editor.setDimensions(CGSize(width: 1, height: 1))
        #expect(editor.current?.size == CGSize(width: 32, height: 24))
        editor.setPosition(CGPoint(x: CGFloat.nan, y: 0))
        #expect(editor.current?.position == CGPoint(x: -250.5, y: 72.125))
    }

    @Test func overviewClearance() throws {
        let editor = make()
        editor.arrange()
        editor.overview = true
        for size in [
            CGSize(width: 870, height: 660), CGSize(width: 400, height: 500), CGSize(width: 1200, height: 390),
        ] {
            editor.resize(size)
            for onLeft in [false, true] {
                editor.overviewOnLeft = onLeft
                #expect(editor.overviewFrame.minX == (onLeft ? 16 : size.width - 212))
                let scene = try #require(editor.scene)
                let painted = editor.camera.view(scene.bounds)
                #expect(!painted.intersects(editor.overviewFrame))
                #expect(CGRect(origin: .zero, size: size).contains(painted))
            }
        }
        editor.zoom(1.4)
        let pinned = editor.camera
        editor.overviewOnLeft = false
        #expect(editor.camera == pinned)
        editor.overview = false
        #expect(editor.camera == pinned)
    }

    @Test func compactOverviewNavigation() throws {
        let editor = make()
        editor.arrange()
        editor.overview = true
        let file = editor.document.file
        let original = try #require(editor.scene?.regions["a"])
        for size in [CGSize(width: 340, height: 260), CGSize(width: 380, height: 350)] {
            editor.resize(size)
            editor.zoom(1 / editor.camera.scale)
            for onLeft in [false, true] {
                editor.overviewOnLeft = onLeft
                editor.center(on: original.center)
                #expect(!editor.overviewFrame.intersects(editor.camera.view(original)))
                editor.pan(CGSize(width: 800, height: 1000))
                editor.select("a", reveal: true)
                #expect(!editor.overviewFrame.intersects(editor.camera.view(original)))
                #expect(CGRect(origin: .zero, size: size).contains(editor.camera.view(original)))
            }
        }
        #expect(editor.document.file == file)
    }

    @Test func flowPaletteAndSave() throws {
        let e = make()
        e.arrange()
        let original = e.document.file
        for (i, symbol) in FlowSymbol.allCases.enumerated() {
            e.addFlow(symbol, at: CGPoint(x: CGFloat(i % 4) * 288 - 330, y: CGFloat(i / 4) * 155 + 180))
            #expect(e.current?.flowSymbol == symbol)
            if symbol == .connector { #expect(e.current?.title == "A") }
        }
        #expect(original.map.ideas.count + 11 == e.document.file.map.ideas.count)
        let saved = try NativePackage.decode(MapDocument.package(e.document.file))
        #expect(saved == e.document.file)
        let shot = try #require(e.scene).png()
        Attachment.record(shot, named: "Flowchart Symbols.png")
    }
}
