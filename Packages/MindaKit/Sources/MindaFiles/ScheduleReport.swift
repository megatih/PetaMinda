import Foundation
import MindaCore

public enum ScheduleReport {
    /// CSV is for reporting. Importable schedules retain their typed values
    /// in the document. A spreadsheet should never run user-authored text.
    public static func csv(_ map: MindMap, only: Set<IdeaID>? = nil) throws -> Data {
        try Task.checkCancellation()
        let tree = try map.index()
        let graph = try ScheduleNetwork(map)
        if let only, only.isEmpty || !only.isSubset(of: tree.positions.keys) { throw MapError.missingIdea }
        var data = Data(
            "Idea ID,Name,Parent ID,Type,Start (local clock),Finish (local clock),Seconds,Completion %,Priority,Status,Assignee,Resources and costs,Dependencies and lag (seconds),Constraint,Managed,Description,Notes\r\n"
                .utf8)
        for id in tree.traversal where only?.contains(id) != false {
            try Task.checkCancellation()
            guard let i = tree.positions[id] else { continue }
            let idea = map.ideas[i]
            let task = idea.task
            let parent = idea.parent.flatMap { only?.contains($0) == false ? nil : $0 }
            var row = [id, idea.title, parent ?? "", task?.kind.rawValue.capitalized ?? "Unscheduled"]
            row += [task?.start.stamp ?? "", task?.finish.stamp ?? "", task.map { String($0.duration) } ?? ""]
            row += [
                task.map { String($0.progress) } ?? "", task.map { String($0.priority) } ?? "",
                task?.status.name ?? "", task?.assignee ?? "",
            ]
            row.append(task?.resourceSummary ?? "")
            let links = task?.predecessors.filter { only?.contains($0.source) != false } ?? []
            row.append(links.map { "\($0.source) · \($0.kind.name) · \($0.lag)" }.joined(separator: "\n"))
            row += [graph.conflicts.contains(id) ? "Conflict" : "", task.map { $0.managed ? "Yes" : "No" } ?? ""]
            row += [task?.summary ?? "", task?.notes ?? ""]
            let line = row.map(field).joined(separator: ",") + "\r\n"
            guard data.count + line.utf8.count <= 128 * 1024 * 1024 else { throw MapError.limitExceeded }
            data.append(contentsOf: line.utf8)
        }
        return data
    }

    private static func field(_ value: String) -> String {
        let first = value.unicodeScalars.first {
            !CharacterSet.whitespacesAndNewlines.union(.controlCharacters).contains($0)
        }
        let formula = first.map { "=+-@＝＋－＠".unicodeScalars.contains($0) } ?? false
        let text = formula ? "'" + value : value
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
