import Foundation
import MindaCore
import MindaFiles
import Testing

struct ScheduleReportTests {
    func sample() throws -> MindMap {
        var map = MindMap(title: "Private plan", id: "root")
        let now = try #require(ScheduleTime(stamp: "2027-02-14 01:30:20"))
        var proposal = PlanItem(start: now, finish: try now.adding(90))
        proposal.assignee = "  @office"
        proposal.priority = 3
        proposal.resources = [ProjectResource("発表", cost: "$450"), ProjectResource("Field, lab", cost: "$200")]
        proposal.notes = "First line\nNew \"line\""
        proposal.summary = "\t+23"
        proposal.setProgress(59)
        var job = Idea(id: "a", parent: "root", title: "=2+3")
        job.task = proposal
        map.ideas.append(job)
        map.ideas.append(Idea(id: "b", parent: "root", title: "Plan meeting"))
        try map.schedule(PlanItem(start: now, finish: now), on: "b")
        try map.addDependency(from: "a", to: "b", lag: 60)
        return map
    }

    @Test func selectionAndQuoting() throws {
        let map = try sample()
        let all = try ScheduleReport.csv(map)
        let text = String(decoding: all, as: UTF8.self)
        #expect(text.hasPrefix("Idea ID,") && text.hasSuffix("\r\n"))
        let rows = try GridSheet(delimited: text, separator: ",")
        #expect(rows.rows == 4 && rows.columns >= 16)
        #expect(text.contains("2027-02-14 01:30:20"))
        #expect(text.contains("発表") && text.contains("$450"))
        #expect(text.contains("Finish to Start") && text.contains("Conflict"))
        #expect(text.contains("First line\nNew \"\"line\"\""))
        #expect(text.contains("'=2+3") && text.contains("'  @office") && text.contains("'\t+23"))
        let selected = try ScheduleReport.csv(map, only: ["b"])
        let subset = String(decoding: selected, as: UTF8.self)
        #expect(!subset.contains("Private plan") && !subset.contains("=2+3"))
        #expect(subset.contains("Plan meeting") && !subset.contains("Finish to Start"))
        #expect(throws: MapError.missingIdea) { try ScheduleReport.csv(map, only: ["absent"]) }
        #expect(throws: MapError.missingIdea) { try ScheduleReport.csv(map, only: []) }
    }

    @Test func invalidAndCancelled() async throws {
        var map = try sample()
        map.ideas[1].task?.progress = 101
        #expect(throws: ScheduleError.invalidTask) { try ScheduleReport.csv(map) }
        let source = try sample()
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try ScheduleReport.csv(source)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
