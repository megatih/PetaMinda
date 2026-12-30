import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

extension PlanKind {
    var name: String {
        switch self {
        case .task: "Task";
        case .milestone: "Milestone";
        case .lane: "Swimlane"
        }
    }
    var symbol: String {
        switch self {
        case .task: "checklist";
        case .milestone: "diamond";
        case .lane: "rectangle.split.1x2"
        }
    }
}

/// All edits, including a possible new idea, stay here until Save.
@Observable final class PlanDraft: Identifiable {
    let id: IdeaID
    let revision: Int
    let prepared: MapFile
    let creating: Bool
    var title: String
    var task: PlanItem
    var issue: String?
    var original: Idea? { prepared.map.idea(id) }

    init(id: IdeaID, revision: Int, prepared: MapFile, creating: Bool, kind: PlanKind, start: ScheduleTime) throws
    {
        guard let idea = prepared.map.idea(id) else { throw MapError.missingIdea }
        var plan = idea.task ?? PlanItem(start: start, finish: start)
        if idea.task == nil { try plan.convert(to: kind) }
        self.id = id
        self.revision = revision
        self.prepared = prepared
        self.creating = creating
        title = idea.title
        task = plan
    }

    func convert(_ kind: PlanKind) {
        do { try task.convert(to: kind); issue = nil } catch { issue = error.localizedDescription }
    }

    func moveStart(to next: ScheduleTime) {
        guard next.valid else { issue = ScheduleError.invalidTime.localizedDescription; return }
        do { try task.shift(next.seconds - task.start.seconds); issue = nil } catch {
            issue = error.localizedDescription
        }
    }

    func resize(_ text: String) {
        do {
            try task.resize(seconds: PlanColumn.parseDuration(text))
            issue = nil
        } catch { issue = error.localizedDescription }
    }
    var candidates: [Idea] {
        let existing = Set(task.predecessors.map(\.source)).union([id])
        return prepared.map.ideas.filter { !existing.contains($0.id) && $0.task != nil && $0.task?.kind != .lane }
    }
}

extension EditorSession {
    var hasTaskSelection: Bool {
        guard ready else { return false }
        let chosen = Set(selection)
        return displayFile.map.ideas.lazy.filter { chosen.contains($0.id) && $0.task != nil }.count == chosen.count
    }
    var canLinkTasks: Bool {
        selection.count == 2 && hasTaskSelection
            && selection.allSatisfy { displayFile.map.idea($0)?.task?.kind != .lane }
    }

    func openTask() {
        guard ready, let id = primary, plan == nil else { return }
        do {
            plan = try PlanDraft(
                id: id, revision: document.revision, prepared: document.file, creating: false, kind: .task,
                start: defaultStart)
        } catch { issue = error.localizedDescription }
    }

    private var defaultStart: ScheduleTime {
        let clock = ScheduleTime.local()
        let now = ScheduleTime(seconds: clock.seconds - clock.seconds % 3600)
        return document.file.map.scheduleOptions.origin ?? now
    }

    func newPlan(_ kind: PlanKind, at date: ScheduleTime? = nil, under parent: IdeaID? = nil) {
        guard draft == nil, plan == nil, let root = scene?.layout.index.roots.first else { return }
        let selected = current
        let within = selected?.task?.kind == .lane || selected?.task == nil
        let group = kind == .lane ? root : (within ? selected?.id : selected?.parent) ?? root
        let next = date ?? (selected?.task?.kind == .lane ? nil : selected?.task?.finish) ?? defaultStart
        do {
            var file = document.file
            let id = try file.map.insert(.child, at: parent ?? group)
            plan = try PlanDraft(
                id: id, revision: document.revision, prepared: file, creating: true, kind: kind, start: next)
        } catch { issue = error.localizedDescription }
    }

    @discardableResult
    func savePlan(_ form: PlanDraft) -> Bool {
        guard plan === form, draft == nil else { return false }
        guard form.revision == document.revision else {
            form.issue = "The map changed during editing. Cancel and reopen the task to use the latest values."
            return false
        }
        let title = form.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !form.creating || !title.isEmpty else { form.issue = "Enter a name for this item."; return false }
        do {
            var file = form.prepared
            let prior = form.original?.title ?? ""
            let rename = form.title != prior
            if rename { try file.map.setTaskTitle(title, on: form.id) }
            try file.map.schedule(form.task, on: form.id)
            if rename || form.creating { try Self.placeIfEnabled(&file) }
            try document.edit(form.creating ? "Add " + form.task.kind.name : "Edit Task", undo: undo) { $0 = file }
            plan = nil
            if form.creating && find.visible { closeFind() }
            synchronize()
            if scene?.regions[form.id] == nil { showMap() }
            select(form.id, reveal: true)
            return true
        } catch {
            form.issue = error.localizedDescription
            return false
        }
    }

    func updateTasks(_ action: String, _ update: (inout PlanItem) throws -> Void) {
        guard hasTaskSelection else { return }
        let ids = Set(selection)
        edit(action) { try $0.map.changeTasks(ids, change: update) }
    }
    func progressTasks(_ value: Double) { updateTasks("Set Completion") { $0.setProgress(value) } }
    func convertTasks(to kind: PlanKind) { updateTasks("Convert to " + kind.name) { try $0.convert(to: kind) } }
    func unplan() {
        guard hasTaskSelection else { return }
        let ids = Set(selection)
        edit("Remove Schedule") { try $0.map.unschedule(ids) }
    }
    func addPredecessor(_ kind: DependencyKind = .finishStart) {
        guard canLinkTasks, let from = selection.first, let to = primary else { return }
        edit("Add Dependency") { try $0.map.addDependency(from: from, to: to, kind: kind) }
    }
    func toggleAutomatic() {
        edit("Automatic Scheduling") { file in try file.map.autoSchedule(!file.map.scheduleOptions.automatic) }
    }
    func changeScheduleOptions(_ name: String, _ change: (inout ScheduleOptions) -> Void) {
        edit(name) { file in change(&file.map.scheduleOptions) }
    }
}

extension MindMap {
    mutating func setTaskTitle(_ title: String, on id: IdeaID) throws {
        try modify(id) {
            if $0.title != title { $0.title = title; $0.labelRuns = nil; $0.richTitle = nil }
        }
    }
}
