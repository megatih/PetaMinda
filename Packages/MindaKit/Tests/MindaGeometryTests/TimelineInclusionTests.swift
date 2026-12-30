import Foundation
import MindaCore
import MindaGeometry
import Testing

struct TimelineInclusionTests {
    @Test func independentFromTheProject() throws {
        var map = try ScheduleLayoutTests().testMap()
        let original = try ScheduleLayout(map, mode: .gantt, width: 700)
        let time = try ScheduleLayout(map, mode: .time, width: 700)
        try map.modify("b") { $0.task?.inTimeMap = false }
        try map.modify("d") { $0.task?.inTimeMap = false }
        try map.modify("g") { $0.task?.inTimeMap = false }
        let changed = try ScheduleLayout(map, mode: .time, width: 700)
        #expect(changed.order == time.order.filter { !["b", "d", "g"].contains($0) })
        #expect(changed.bars["f"] != nil && changed.bars["g"] == nil)
        #expect(changed.arrows.count < time.arrows.count)
        #expect(changed.lanes.contains { $0.id == "a" })
        let project = try ScheduleLayout(map, mode: .gantt, width: 700)
        #expect(project.order == original.order && project.bars["g"] != nil && project.bars["f"] == nil)
        #expect(map.idea("c")?.task?.predecessors.first?.source == "b")
        #expect(try ScheduleLayout(map, mode: .time, width: 700, only: ["b"]).bars.isEmpty)
    }
}
