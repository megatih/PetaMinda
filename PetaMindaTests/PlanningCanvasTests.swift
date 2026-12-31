import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct PlanningCanvasTests {
    func window() -> NSWindow {
        _ = NSApplication.shared
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 940, height: 460), styleMask: .borderless, backing: .buffered,
            defer: false)
        window.isReleasedWhenClosed = false
        return window
    }
    @Test func emptyDatesAreReadable() throws {
        let panel = window()
        defer { panel.close() }
        let editor = WorkspaceTests().sample()
        editor.changeWorkspace(.project)
        let pane = try #require(editor.activeSchedule)
        let board = ScheduleBoard(editor: editor, pane: pane)
        panel.contentView = board
        panel.setContentSize(CGSize(width: 1160, height: 760))
        board.refresh()
        board.layoutSubtreeIfNeeded()
        let table = board.table
        #expect(board.chart.visibleRect.width >= 460)
        board.takeFocus()
        #expect(panel.firstResponder === table)
        try #require(board.chart.accessibilityPerformPress())
        editor.focusActive()
        #expect(panel.firstResponder === board.chart)
        for column in ["start", "finish"] {
            let index = table.column(withIdentifier: .init(column))
            try #require(index >= 0)
            let row = try #require(pane.scene?.rowPositions["a"])
            let view = try #require(table.view(atColumn: index, row: row, makeIfNecessary: true) as? NSTableCellView)
            let field = try #require(view.textField)
            #expect(field.stringValue == "Not scheduled")
            #expect(field.textColor == .labelColor && !field.isEditable)
            #expect(table.visibleRect.contains(field.convert(field.bounds, to: table)))
        }
        pane.preferredTableWidth = 300
        panel.setContentSize(CGSize(width: 650, height: 425))
        board.layoutSubtreeIfNeeded()
        #expect(table.visibleRect.width <= 300 && board.chart.visibleRect.width >= 300)
        #expect(table.bounds.width > table.visibleRect.width)
    }

    @Test func ganttTracksTable() throws {
        let panel = window()
        defer { panel.close() }
        let editor = try PlanningTests().sample()
        editor.edit("Extend") { file in
            for i in 0..<48 {
                var task = Idea(id: "item \(i)", parent: "r", title: "Later work \(i)")
                task.task = file.map.idea("b")?.task
                file.map.ideas.append(task)
            }
        }
        editor.changeWorkspace(.project)
        let pane = try #require(editor.activeSchedule)
        let board = ScheduleBoard(editor: editor, pane: pane)
        panel.contentView = board
        #expect(board.delegate !== board)
        board.refresh()
        panel.contentView?.layoutSubtreeIfNeeded()
        board.layoutSubtreeIfNeeded()
        let table = board.table
        #expect(table.numberOfRows == 52)
        #expect(table.numberOfColumns == 5)
        #expect(board.chart.accessibilityLabel() == "Gantt chart")
        #expect(table.accessibilityLabel() == "Project tasks")
        let scene = try #require(pane.scene)
        func aligned(_ id: String) throws -> Bool {
            let n = try #require(scene.rowPositions[id])
            let bar = try #require(scene.layout.bars[id])
            let a = board.chart.convert(bar.frame.center, to: board)
            let b = table.convert(table.rect(ofRow: n).center, to: board)
            return abs(a.y - b.y) < 1
        }
        #expect(try aligned("a"))
        table.selectRowIndexes([3], byExtendingSelection: false)
        #expect(editor.primary == "b")
        editor.select("item 32", reveal: true)
        board.refresh()
        board.layoutSubtreeIfNeeded()
        #expect(table.selectedRow == 36)
        #expect(try aligned("item 32"))
        #expect(board.chart.visibleRect.minY > 0)
        let clip = board.chart.enclosingScrollView!.contentView
        clip.scroll(to: CGPoint(x: 0, y: 216))
        #expect(try aligned("item 5"))
        #expect(abs(board.chart.visibleRect.minY - 216) < 1)
        #expect(abs(table.visibleRect.minY + (table.headerView?.frame.height ?? 0) - 216) < 1)
        pane.showChart = false
        pane.columns.insert(.assignee)
        board.refresh()
        board.layoutSubtreeIfNeeded()
        #expect(table.numberOfColumns == 6 && table.visibleRect.width > 800)
        pane.showChart = true
        board.refresh()
        board.layoutSubtreeIfNeeded()
        #expect(try aligned("item 5"))
        editor.select("a")
        editor.fold()
        board.refresh()
        #expect(table.numberOfRows == 51 && table.selectedRow == 1)
    }

    @Test func timelineMouseKeyboardAndCancellation() throws {
        let panel = window()
        defer { panel.close() }
        let editor = try PlanningTests().sample()
        editor.changeWorkspace(.time)
        let pane = try #require(editor.activeSchedule)
        let board = ScheduleBoard(editor: editor, pane: pane)
        panel.contentView = board
        #expect(board.delegate !== board)
        pane.resize(930)
        board.refresh()
        board.layoutSubtreeIfNeeded()
        let chart = board.chart
        func pointer(_ type: NSEvent.EventType, _ point: CGPoint, _ count: Int = 1) throws -> NSEvent {
            try #require(
                NSEvent.mouseEvent(
                    with: type, location: chart.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                    windowNumber: panel.windowNumber, context: nil, eventNumber: 1, clickCount: count, pressure: 1)
            )
        }
        func key(_ code: UInt16) throws {
            let event = try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                    windowNumber: panel.windowNumber, context: nil, characters: "",
                    charactersIgnoringModifiers: "", isARepeat: false, keyCode: code))
            chart.keyDown(with: event)
        }
        let a = try #require(pane.scene?.layout.bars["a"])
        let start = a.frame.center
        let end = CGPoint(x: start.x + 40, y: start.y)
        let original = editor.document.file
        chart.mouseDown(with: try pointer(.leftMouseDown, start))
        chart.mouseDragged(with: try pointer(.leftMouseDragged, end))
        try key(53)
        chart.mouseUp(with: try pointer(.leftMouseUp, end))
        #expect(editor.document.file == original)
        chart.mouseDown(with: try pointer(.leftMouseDown, start))
        chart.mouseDragged(with: try pointer(.leftMouseDragged, end))
        chart.mouseUp(with: try pointer(.leftMouseUp, end))
        #expect(editor.current?.task?.start != a.item.start)
        board.refresh()
        let moved = try #require(pane.scene?.layout.bars["a"])
        let endpoint = CGPoint(x: moved.frame.maxX - 2, y: moved.frame.midY)
        let longer = CGPoint(x: endpoint.x + 28, y: endpoint.y)
        chart.mouseDown(with: try pointer(.leftMouseDown, endpoint))
        chart.mouseDragged(with: try pointer(.leftMouseDragged, longer))
        chart.mouseUp(with: try pointer(.leftMouseUp, longer))
        #expect(editor.current!.task!.duration > moved.item.duration)
        board.refresh()
        let target = try #require(pane.scene?.layout.bars["c"])
        let event = try pointer(.leftMouseDown, target.frame.center, 2)
        chart.mouseDown(with: event)
        #expect(editor.plan?.id == "c")
        editor.plan = nil
        let menu = try #require(chart.menu(for: try pointer(.rightMouseDown, target.frame.center)))
        #expect(menu.items.contains { $0.title == "Task Details…" })
        editor.select("a")
        try key(124)
        #expect(editor.primary != "a")
        try key(49)
        #expect(editor.plan?.id == editor.primary)
        let rep = try #require(board.bitmapImageRepForCachingDisplay(in: board.bounds))
        board.cacheDisplay(in: board.bounds, to: rep)
    }
}
