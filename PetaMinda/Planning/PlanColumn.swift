import Foundation
import MindaCore
import MindaGeometry
import MindaRender

enum PlanColumn: String, CaseIterable, Identifiable {
    case title, progress, duration, start, finish, assignee, priority, status, resources, summary
    var id: Self { self }
    var name: String {
        switch self {
        case .title: String(localized: "Task")
        case .progress: String(localized: "Done")
        case .duration: String(localized: "Duration")
        case .start: String(localized: "Start")
        case .finish: String(localized: "Finish")
        case .assignee: String(localized: "Assigned to")
        case .priority: String(localized: "Priority")
        case .status: String(localized: "Status")
        case .resources: String(localized: "Resources")
        case .summary: String(localized: "Description")
        }
    }
    var width: CGFloat {
        switch self {
        case .title: 190
        case .progress, .priority: 64
        case .duration: 100
        case .start, .finish: 148
        case .assignee, .status: 112
        case .resources, .summary: 180
        }
    }
    var hint: String {
        switch self {
        case .duration: String(localized: "Enter a duration like 2d 4h 15m or 0s for a milestone.")
        case .start, .finish: String(localized: "Enter a local date and time, for example 2027-03-01 09:00:00.")
        case .progress: String(localized: "Use a percentage from 0 to 100.")
        case .priority: String(localized: "Use a priority from 0 to 10.")
        case .status, .resources: String(localized: "Open the task to change this value.")
        default: name
        }
    }
    func editable(_ idea: Idea) -> Bool {
        if self == .title { return true }
        guard let task = idea.task, task.kind != .lane else { return false }
        return self != .status && self != .resources
    }

    static func parseDuration(_ text: String) throws -> Int {
        var result = 0
        var quantity: Int?
        var seen = false
        for c in text.lowercased() {
            if c.isWhitespace { continue }
            if let digit = c.wholeNumberValue, c.isASCII {
                let n = quantity ?? 0
                guard n < 1_000_000_000_000 else { throw ScheduleError.invalidTime }
                quantity = n * 10 + digit
            } else {
                guard let amount = quantity,
                    let unit = ["d": ScheduleTime.day, "h": 3600, "m": 60, "s": 1][String(c)],
                    amount <= 300_000_000_000 / unit
                else { throw ScheduleError.invalidTime }
                result += amount * unit
                guard result <= 300_000_000_000 else { throw ScheduleError.invalidTime }
                quantity = nil
                seen = true
            }
        }
        guard seen, quantity == nil else { throw ScheduleError.invalidTime }
        return result
    }

    func value(_ idea: Idea, range: TaskRange?) -> String {
        let plan = idea.task
        let task = plan?.kind == .lane ? nil : plan
        switch self {
        case .title: return idea.title
        case .start: return (task?.start ?? range?.start)?.stamp ?? ""
        case .finish: return (task?.finish ?? range?.finish)?.stamp ?? ""
        case .duration: return (task?.duration ?? range?.duration).map(ScheduleTime.durationText) ?? ""
        case .progress: return task?.completion ?? ""
        case .assignee: return plan?.assignee ?? ""
        case .priority: return task.map { String($0.priority) } ?? ""
        case .status: return task?.status.name ?? ""
        case .resources: return plan?.resourceSummary ?? ""
        case .summary: return plan?.summary ?? ""
        }
    }

    func apply(_ text: String, to task: inout PlanItem) throws {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch self {
        case .title, .status, .resources: throw ScheduleError.invalidTask
        case .duration: try task.resize(seconds: Self.parseDuration(value))
        case .progress:
            var fraction = value
            if fraction.last == "%" { fraction.removeLast() }
            let number = fraction.trimmingCharacters(in: .whitespaces)
            guard let amount = Double(number) ?? (try? Double(number, format: .number)), (0...100).contains(amount)
            else { throw ScheduleError.invalidTask }
            task.setProgress(amount)
        case .assignee: task.assignee = value
        case .summary: task.summary = value
        case .priority:
            guard let priority = Int(value), (0...10).contains(priority) else { throw ScheduleError.invalidTask }
            task.priority = priority
        case .start, .finish:
            guard let time = ScheduleTime(stamp: value) else { throw ScheduleError.invalidTime }
            if self == .start {
                try task.shift(time.seconds - task.start.seconds)
            } else {
                try task.resize(seconds: time.seconds - task.start.seconds)
            }
        }
    }
}

extension EditorSession {
    @discardableResult
    func editCell(_ id: IdeaID, column: PlanColumn, text: String, revision: Int) -> Bool {
        guard draft == nil, revision == document.revision,
            let idea = displayFile.map.idea(id), column.editable(idea)
        else { return false }
        if column == .title {
            return edit("Edit Task Name", reflow: true) { try $0.map.setTaskTitle(text, on: id) }
        }
        let saved = edit("Edit " + column.name) { file in
            try file.map.changeTasks([id]) { try column.apply(text, to: &$0) }
        }
        if !saved { issue = [issue, column.hint].compactMap { $0 }.joined(separator: " ") }
        return saved
    }
}
