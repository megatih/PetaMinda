import Foundation
import MindaCore
import MindaRender
import Testing
import MindaFiles

struct GuidedMapTests {
    @Test func topicAndOutline() throws {
        var guide = GuidedMap(.topic)
        #expect(throws: GuideIssue.topic) { try guide.build() }
        guide.title = "  都市の森  "
        guide.pages[0].text = "Walk\n  Route\n    北口\nPhotograph"
        let source = try MapImage.encode(#require(MapMarker.star.image(side: 90)))
        guide.art = source
        let file = try guide.build()
        #expect(file.map.title == "都市の森" && file.map.ideas.count == 5)
        #expect(file.map.ideas[3].parent == file.map.ideas[2].id)
        #expect(file.map.ideas[4].parent == file.map.ideas[0].id)
        #expect(file.map.pictures.count == 1 && file.resources.values.first == source)
        #expect(try guide.build().map.id != file.map.id)
        guide.art = Data([0, 1])
        #expect(throws: MapError.invalidFile) { try guide.build() }
        var report = GuidedMap(.document)
        report.title = "Estuary survey"
        report.pages[1].heading = "Method"
        report.pages[1].text = "Water samples\n  Salinity"
        report.pages[report.pages.count - 1].text = "Decision"
        let result = try report.build()
        #expect(
            result.map.ideas.map(\.title) == [
                "Estuary survey", "Method", "Water samples", "Salinity", "Conclusion", "Decision",
            ])
        var blank = GuidedMap(.day)
        #expect(throws: GuideIssue.empty) { try blank.build() }
        blank.pages[0].text = Array(repeating: "Visit", count: 20).joined(separator: "\n")
        #expect(throws: GuideIssue.limit) { try blank.build() }
    }

    @Test func tasks() throws {
        let base = try #require(ScheduleTime(stamp: "2028-02-29 22:00:00"))
        var guide = GuidedMap(.day)
        guide.day = base
        guide.pages[0].text = "\n   Workshop\nPacking"
        guide.pages[1].text = "Meet"
        guide.pages[2].text = "Dinner"
        let file = try guide.build()
        let tasks = file.map.ideas.compactMap(\.task)
        #expect(tasks.count == 4)
        #expect(tasks[0].start.stamp == "2028-02-29 08:00:00")
        #expect(tasks[0].priority < tasks[1].priority && tasks[1].start == tasks[0].finish)
        #expect(tasks[2].start.stamp == "2028-02-29 13:00:00")
        #expect(tasks[3].start.stamp == "2028-02-29 18:00:00")
        guide.day = ScheduleTime(seconds: Int.max)
        #expect(throws: ScheduleError.invalidTime) { try guide.build() }
        var goal = GuidedMap(.goals)
        #expect(goal.pages.count == 5)
        goal.pages[0].goals[0].deadline = base
        goal.pages[0].goals[0].step = "Write the plan"
        #expect(throws: GuideIssue.goal) { try goal.build() }
        goal.pages[0].goals[0].name = "Apply"
        let plan = try goal.build()
        #expect(plan.map.ideas.count == 4)
        #expect(plan.map.ideas[2].task?.kind == .milestone && plan.map.ideas[2].task?.start == base)
        #expect(plan.map.ideas[3].parent == plan.map.ideas[2].id)
    }

    @Test func coaching() throws {
        var coach = GuidedMap(.coaching)
        coach.title = "Field team"
        for i in coach.pages.indices { coach.pages[i].text = "Feedback \(i)" }
        let map = try coach.build().map
        #expect(map.ideas.count == 7)
        let colors = Set(map.ideas.dropFirst().map(\.style.ink))
        #expect(colors.count == 3)
        #expect(try map.index().visible.count == 7)
        coach.pages[1].text = String(repeating: "x", count: 8192)
        #expect(throws: GuideIssue.limit) { try coach.build() }
    }
}
