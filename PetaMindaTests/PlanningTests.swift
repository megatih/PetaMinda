import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct PlanningTests {
    let day = ScheduleTime.day
    let first = ScheduleTime(seconds: 1_800_000_000)
    func sample() throws -> EditorSession {
        let editor = WorkspaceTests().sample()
        try editor.document.edit("Schedule", undo: nil) { file in
            try file.map.schedule(PlanItem(start: first, finish: try first.adding(day)), on: "a")
            try file.map.schedule(
                PlanItem(start: try first.adding(day / 2), finish: try first.adding(day)), on: "b")
            try file.map.schedule(
                PlanItem(start: try first.adding(day * 2), finish: try first.adding(day * 2)), on: "c")
        }
        editor.synchronize()
        editor.select("a")
        return editor
    }

    @Test func badgeModeAndMembership() throws {
        let editor = try sample()
        let original = editor.document.file
        let history = UndoManager()
        history.groupsByEvent = false
        editor.undo = history
        history.beginUndoGrouping()
        editor.showTaskBadges(.timeMap)
        history.endUndoGrouping()
        #expect(editor.document.file.map.taskBadges == .timeMap)
        #expect(editor.scene?.details.filter { $0.kind == .tasks }.count == 2)
        history.undo()
        editor.synchronize()
        #expect(editor.document.file == original)
        history.redo()
        editor.synchronize()
        editor.undo = nil
        editor.openTask()
        let form = try #require(editor.plan)
        form.task.inTimeMap = false
        #expect(editor.savePlan(form))
        let result = editor.document.file
        #expect(result.map.idea("a")?.task?.inTimeMap == false)
        #expect(editor.scene?.details.filter { $0.kind == .tasks }.map(\.owner) == ["b"])
        #expect(try NativePackage.decode(MapDocument.package(result)) == result)
        let exchange = try IMXWriter.write(result)
        #expect(exchange.notices.contains(.task))
        let reread = try IMXReader.read(exchange.data)
        #expect(reread.map.idea("a")?.task?.finish == original.map.idea("a")?.task?.finish)
        editor.showTaskBadges(.hidden)
        #expect(editor.scene?.details.contains { $0.kind == .tasks } == false)
    }

    @Test func synchronizedPlanningAndHistory() throws {
        let editor = try sample()
        let original = editor.document.file
        editor.changeWorkspace(.time)
        let time = try #require(editor.activeSchedule)
        time.resize(600)
        editor.zoomActive(1.5)
        #expect(time.scene?.layout.axis.width == 900)
        editor.splitWorkspace(.beside, with: .project)
        editor.activate(.project)
        let gantt = try #require(editor.activeSchedule)
        gantt.resize(590)
        #expect(gantt.scale == 1 && time.scale == 1.5)
        #expect(gantt.scene?.layout.rows.count == 4 && time.scene?.layout.bars.count == 3)
        #expect(editor.document.file == original)
        editor.setSelection(["a", "b"])
        editor.addPredecessor()
        #expect(gantt.scene?.layout.conflicts == ["b"] && time.scene?.layout.arrows.count == 1)
        let book = UndoManager()
        book.groupsByEvent = false
        editor.undo = book
        book.beginUndoGrouping()
        editor.toggleAutomatic()
        book.endUndoGrouping()
        #expect(
            editor.document.file.map.idea("b")?.task?.start == editor.document.file.map.idea("a")?.task?.finish)
        #expect(gantt.scene?.layout.conflicts.isEmpty == true)
        book.undo()
        editor.synchronize()
        #expect(time.scene?.layout.conflicts == ["b"])
        book.redo()
        editor.synchronize()
        #expect(time.scene?.layout.conflicts.isEmpty == true)
        editor.undo = nil
        editor.progressTasks(100)
        #expect(editor.current?.task?.status == .complete)
        editor.changeScheduleOptions("Relative Time") { $0.percentage = true }
        #expect(time.scene?.layout.axis.percentage == true)
        editor.unplan()
        #expect(time.scene?.layout.bars.count == 1 && gantt.scene?.layout.rows.count == 4)
        #expect(try NativePackage.decode(NativePackage.encode(editor.document.file)) == editor.document.file)
        editor.endSplit()
        #expect(time.scene == nil)
        editor.changeWorkspace(.map)
        #expect(editor.primary == "b" && editor.activeSchedule == nil)
    }

    @Test func draftTransactions() throws {
        let editor = try sample()
        let original = editor.document.file
        editor.changeWorkspace(.time)
        editor.openTask()
        let edit = try #require(editor.plan)
        edit.title = "Revised"
        edit.task.setStatus(.atRisk)
        edit.task.resources = [ProjectResource("Sound", cost: "175")]
        edit.moveStart(to: try first.adding(day))
        #expect(edit.task.duration == day)
        editor.plan = nil
        #expect(editor.document.file == original && !editor.savePlan(edit))
        editor.openTask()
        let stale = try #require(editor.plan)
        editor.editSelection("Change") { $0.title = "Another change" }
        #expect(!editor.savePlan(stale))
        #expect(stale.issue != nil && editor.current?.title == "Another change")
        editor.plan = nil
        editor.openTask()
        let changed = try #require(editor.plan)
        changed.title = "Arrive"
        changed.task.assignee = "Noah"
        changed.task.predecessors = [TaskDependency(source: "a")]
        #expect(!editor.savePlan(changed) && changed.issue != nil)
        changed.task.predecessors = [TaskDependency(source: "b", kind: .startStart)]
        #expect(editor.savePlan(changed))
        #expect(editor.current?.title == "Arrive" && editor.current?.task?.assignee == "Noah")
        editor.newPlan(.lane, at: first)
        let lane = try #require(editor.plan)
        lane.title = "Swimlane"
        #expect(editor.savePlan(lane))
        #expect(editor.primary == lane.id && editor.current?.task?.kind == .lane)
        editor.newPlan(.milestone, at: first)
        let marker = try #require(editor.plan)
        #expect(!editor.savePlan(marker))
        marker.title = "Opening"
        #expect(editor.savePlan(marker))
        #expect(editor.current?.parent == lane.id && editor.current?.task?.kind == .milestone)
        editor.convertTasks(to: .task)
        #expect(editor.current?.task?.duration == day)
        editor.select(lane.id)
        editor.fold()
        #expect(editor.activeSchedule?.scene?.layout.bars[marker.id] == nil)
        editor.fold()
        #expect(editor.activeSchedule?.scene?.layout.lanes.first { $0.id == lane.id }?.members == [marker.id])
    }

    @Test func tableFieldsAndChartGestures() throws {
        let editor = try sample()
        editor.changeWorkspace(.project)
        let pane = try #require(editor.activeSchedule)
        pane.resize(800)
        let revision = editor.document.revision
        #expect(editor.editCell("a", column: .title, text: "First session", revision: revision))
        #expect(editor.current?.title == "First session")
        #expect(!editor.editCell("a", column: .assignee, text: "Priya", revision: revision))
        func change(_ column: PlanColumn, _ value: String) -> Bool {
            editor.editCell("a", column: column, text: value, revision: editor.document.revision)
        }
        #expect(change(.assignee, "Priya"))
        #expect(change(.duration, "2d 3h 20m"))
        #expect(editor.current?.task?.duration == 184800)
        #expect(change(.progress, "59%"))
        #expect(change(.priority, "7"))
        #expect(change(.start, "2027-02-03 04:00:00"))
        #expect(editor.current?.task?.finish.stamp == "2027-02-05 07:20:00")
        #expect(!change(.finish, "2025-02-03 04:00:00"))
        #expect(!change(.progress, "101") && !change(.priority, "50"))
        #expect(!change(.duration, "-5d") && !change(.duration, "1oops") && !change(.duration, "5d3"))
        #expect(editor.current?.task?.priority == 7 && editor.current?.task?.progress == 59)
        #expect(change(.finish, "2027-02-05 04:00:00"))
        let scene = try #require(pane.scene)
        let drag = ScheduleDrag(
            id: "a", scene: scene, action: .move, origin: .zero, revision: editor.document.revision)
        let prior = editor.document.file
        let next = try drag.updated(dx: 80, snap: 3600)
        #expect(next.start > editor.current!.task!.start && next.duration == 2 * day)
        #expect(editor.document.file == prior)
        editor.applyDrag(drag, to: next)
        #expect(editor.current?.task == next)
        editor.applyDrag(drag, to: try drag.updated(dx: 100, snap: 1))
        #expect(editor.current?.task == next)
        editor.navigatePlanning(.down, in: pane)
        #expect(editor.primary == "c")
        editor.navigatePlanning(.up, in: pane)
        #expect(editor.primary == "a")
        editor.changeWorkspace(.time)
        let time = try #require(editor.activeSchedule)
        let taskOrder = try #require(time.scene?.layout.order)
        editor.select(taskOrder.first)
        editor.navigatePlanning(.right, in: time)
        #expect(editor.primary != taskOrder.first)
    }
}

extension PlanningTests {
    @Test func exportScopeAndTimeSettings() async throws {
        let editor = try sample()
        editor.changeWorkspace(.time)
        let original = editor.document.file
        for output in PlanOutput.allCases {
            let data = try await output.data(from: original.map, only: ["b"])
            switch output {
            case .csv:
                let contents = String(decoding: data, as: UTF8.self)
                #expect(contents.contains("Board") && !contents.contains("Arrival"))
            case .pdf: #expect(data.starts(with: Data("%PDF".utf8)))
            case .time, .gantt, .table: #expect(MapImage.decode(data) != nil)
            }
        }
        #expect(editor.document.file == original)
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await PlanOutput.gantt.data(from: original.map, only: nil)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        editor.changeScheduleOptions("Set Dates") {
            $0.origin = first; $0.horizon = ScheduleTime(seconds: 0)
        }
        #expect(editor.document.file == original && editor.issue != nil)
        let pane = try #require(editor.activeSchedule)
        pane.linking = .dependency
        editor.selectPlanned("a", in: pane)
        editor.selectPlanned("b", in: pane)
        #expect(pane.scene?.layout.conflicts == ["b"] && pane.linking == nil)
        pane.linking = .relationship
        editor.selectPlanned("a", in: pane)
        editor.selectPlanned("c", in: pane)
        #expect(editor.document.file.map.connections.count == 1)
        editor.select("a")
        editor.openTask()
        let draft = try #require(editor.plan)
        draft.resize("4d")
        #expect(draft.task.duration == 4 * day)
        draft.resize("2x")
        #expect(draft.issue != nil && draft.task.duration == 4 * day)
        draft.convert(.milestone)
        #expect(draft.task.kind == .milestone)
    }
}
