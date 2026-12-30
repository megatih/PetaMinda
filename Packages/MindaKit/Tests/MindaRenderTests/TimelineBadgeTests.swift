import Foundation
import MindaCore
import Testing
@testable import MindaRender

struct TimelineBadgeTests {
    @Test func filter() throws {
        var map = MindMap(title: "Build", id: "r")
        let start = ScheduleTime(seconds: 1_800_000_000)
        let end = try start.adding(ScheduleTime.day)
        for (n, id) in ["a", "b", "c", "d"].enumerated() {
            var branch = Idea(id: id, parent: "r", title: id, position: CGPoint(x: 365, y: n * 118 - 150))
            var item = PlanItem(start: start, finish: id == "b" ? start : end)
            if id == "c" { try item.convert(to: .lane) }
            if id == "d" { item.inTimeMap = false }
            branch.task = item
            branch.content.note = MapNote("Extra")
            map.ideas.append(branch)
        }
        func badges(_ scene: MapScene) -> Set<String> {
            Set(scene.details.filter { $0.kind == .tasks }.map(\.owner))
        }
        let ordinary = try MapScene(MapFile(map: map))
        #expect(map.taskBadges == .all)
        #expect(badges(ordinary) == ["a", "b", "c", "d"])
        map.taskBadges = .timeMap
        let filtered = try MapScene(MapFile(map: map))
        #expect(badges(filtered) == ["a"])
        let slot = try #require(filtered.details.first { $0.kind == .tasks })
        #expect(filtered.detail(at: CGPoint(x: slot.frame.midX, y: slot.frame.midY)) == slot)
        #expect(filtered.details.filter { $0.kind == .notes }.count == 4)
        map.taskBadges = .hidden
        let off = try MapScene(MapFile(map: map))
        #expect(badges(off).isEmpty && off.details.count == 4)
        #expect(map.hiddenDetails == [.tasks])
        map.taskBadges = .all
        #expect(try MapScene(MapFile(map: map)).png() == ordinary.png())
    }
}
