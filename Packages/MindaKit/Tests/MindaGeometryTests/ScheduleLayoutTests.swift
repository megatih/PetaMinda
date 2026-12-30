import Foundation
import MindaCore
import MindaGeometry
import Testing

struct ScheduleLayoutTests {
    func testMap() throws -> MindMap {
        var plan = MindMap(title: "Community garden", id: "root")
        let base = try #require(ScheduleTime(stamp: "2028-02-20 09:00:00"))
        let day = ScheduleTime.day
        for (i, id) in ["a", "b", "c", "d", "e", "f", "g"].enumerated() {
            var idea = Idea(id: id, parent: i > 0 && i <= 4 ? "a" : "root", title: "Work \(i)")
            let date = try base.adding(i < 4 ? 0 : i * day)
            var task = PlanItem(start: date, finish: try date.adding([0, day, 2 * day, 0, day, day, day][i]))
            if id == "a" { try task.convert(to: .lane) }
            if id == "f" { task.managed = false }
            idea.task = task
            plan.ideas.append(idea)
        }
        try plan.addDependency(from: "b", to: "c", kind: .startStart)
        try plan.addDependency(from: "e", to: "b", kind: .finishFinish)
        try plan.connect("c", to: "d")
        return plan
    }

    @Test func exactAxisAndLabels() throws {
        let start = try #require(ScheduleTime(stamp: "2028-02-25 03:00:00"))
        let end = try start.adding(10 * ScheduleTime.day)
        let axis = try ScheduleAxis(start: start, end: end, width: 1250, options: ScheduleOptions())
        #expect(axis.unit == .day && axis.ticks.count > 5)
        #expect(axis.ticks.contains { $0.date.stamp.hasPrefix("2028-02-29") })
        for moment in [start, end, try start.adding(10259)] {
            #expect(try axis.time(at: axis.x(moment)) == moment)
        }
        var options = ScheduleOptions()
        options.percentage = true
        let percent = try ScheduleAxis(start: start, end: end, width: 1200, options: options)
        #expect(percent.ticks.first?.label == "0%" && percent.ticks.last?.label == "100%")
        #expect(abs(percent.x(try start.adding(5 * ScheduleTime.day)) - 600) < 0.01)
        options.percentage = false
        options.origin = try start.adding(-2 * ScheduleTime.day)
        for unit in ScheduleUnit.allCases {
            options.unit = unit
            let range = try ScheduleAxis(
                start: start, end: try start.adding(12 * unit.seconds), width: 850, options: options)
            #expect(range.ticks.count > 1 && range.ticks.count < 32)
            #expect(range.start == options.origin)
            #expect(range.unit == unit)
            #expect(zip(range.ticks, range.ticks.dropFirst()).allSatisfy { $1.x - $0.x >= 48 })
        }
        options.horizon = try end.adding(3 * ScheduleTime.day)
        #expect(try ScheduleAxis(start: start, end: end, width: 600, options: options).end == options.horizon)
        options.horizon = try start.adding(-10 * ScheduleTime.day)
        #expect(throws: ScheduleError.invalidTime) {
            try ScheduleAxis(start: start, end: end, width: 670, options: options)
        }
        var broken = MindMap()
        broken.scheduleOptions = options
        #expect(throws: ScheduleError.invalidTime) { try broken.index() }
        let instant = try ScheduleAxis(start: start, end: start, width: 410, options: ScheduleOptions())
        #expect(instant.span > 0 && instant.x(start) > 150 && instant.x(start) < 260)
        #expect(throws: ScheduleError.range) {
            try ScheduleAxis(start: start, end: end, width: 0, options: options)
        }
        #expect(throws: ScheduleError.invalidTime) { try axis.time(at: .nan) }
        let centuries = try ScheduleAxis(
            start: ScheduleTime(seconds: ScheduleTime.minimum), end: ScheduleTime(seconds: ScheduleTime.maximum),
            width: 690, options: ScheduleOptions())
        #expect(centuries.ticks.count <= 16)
    }

    @Test func timelinePackingAndEdges() throws {
        var plan = try testMap()
        let layout = try ScheduleLayout(plan, mode: .time, width: 940)
        #expect(Set(layout.bars.keys) == ["b", "c", "d", "e", "f", "g"])
        #expect(layout.lanes.count == 2)
        #expect(layout.lanes.first(where: { $0.id == "a" })?.members.count == 4)
        #expect(layout.arrows.count == 3 && layout.arrows.filter { $0.dependency == nil }.count == 1)
        #expect(layout.conflicts == ["b"])
        for bar in layout.bars.values {
            #expect(layout.hit(bar.frame.center) == bar.id)
            #expect(layout.bounds.contains(bar.pickFrame))
            for other in layout.bars.values where other.id != bar.id {
                #expect(!bar.pickFrame.intersects(other.pickFrame))
            }
        }
        #expect(layout.hit(.zero) == nil)
        let milestone = try #require(layout.bars["d"])
        #expect(milestone.kind == .milestone && milestone.frame.width == milestone.frame.height)
        #expect(try layout.edit("b", action: .move, by: 0).start == plan.idea("b")?.task?.start)
        let original = try #require(plan.idea("b")?.task)
        let oneDay = layout.axis.x(original.finish) - layout.axis.x(original.start)
        let stretched = try layout.edit("b", action: .finish, by: oneDay, snap: 60)
        #expect(stretched.duration == ScheduleTime.day * 2)
        let moved = try layout.edit("b", action: .move, by: -oneDay, snap: 60)
        #expect(moved.finish == original.start && moved.duration == original.duration)
        let resized = try layout.edit("b", action: .start, by: -oneDay)
        #expect(resized.finish == original.finish && resized.duration == original.duration * 2)
        #expect(throws: ScheduleError.invalidTime) { try layout.edit("b", action: .start, by: oneDay * 3) }
        #expect(throws: ScheduleError.invalidTask) { try layout.edit("d", action: .finish, by: oneDay) }
        plan.scheduleOptions.connections = false
        #expect(try ScheduleLayout(plan, mode: .time, width: 480).arrows.isEmpty)
    }

    @Test func rowsAndFolding() throws {
        var map = try testMap()
        let gantt = try ScheduleLayout(map, mode: .gantt, width: 1120)
        #expect(gantt.rows.map(\.id) == ["root", "a", "b", "c", "d", "e", "g"])
        #expect(gantt.bars["f"] == nil && gantt.bars["root"] == nil)
        #expect(gantt.rows[1].range?.duration == 5 * ScheduleTime.day)
        #expect(gantt.arrows.count == 2)
        for row in gantt.rows {
            if let bar = gantt.bars[row.id] { #expect(row.frame.midY == bar.frame.midY) }
        }
        map.ideas[1].collapsed = true
        let folded = try ScheduleLayout(map, mode: .gantt, width: 300)
        #expect(folded.rows.map(\.id) == ["root", "a", "g"])
        #expect(folded.rows[1].range == gantt.rows[1].range)
        let empty = try ScheduleLayout(MindMap(), mode: .time, width: 830)
        #expect(empty.bars.isEmpty && empty.lanes.isEmpty && empty.bounds.height > 0)
    }

    @Test func simultaneousMilestones() throws {
        var plan = MindMap(title: "Release", id: "root")
        for n in 0..<1200 {
            var idea = Idea(id: String(n), parent: "root", title: "Step \(n)")
            idea.task = PlanItem(start: ScheduleTime(seconds: 0), finish: ScheduleTime(seconds: 0))
            plan.ideas.append(idea)
        }
        let layout = try ScheduleLayout(plan, mode: .time, width: 560)
        #expect(Set(layout.bars.values.map(\.frame.midY)).count == 1200)
        #expect(layout.bounds.height < 75000)
        let final = try #require(layout.bars["1199"])
        #expect(layout.hit(final.frame.center) == "1199")
    }
}

extension ScheduleLayoutTests {
    @Test func legibleTimeLabels() throws {
        let start = try #require(ScheduleTime(stamp: "2027-02-08 08:00:00"))
        var map = MindMap(title: "Gate", id: "root")
        try map.schedule(PlanItem(start: start, finish: try start.adding(17 * ScheduleTime.day)), on: "root")
        let id = try map.add(to: "root", title: "Record tidal range")
        var entry = PlanItem(
            start: try start.adding(2 * ScheduleTime.day), finish: try start.adding(4 * ScheduleTime.day))
        entry.setStatus(.onTrack)
        try map.schedule(entry, on: id)
        let broad = try ScheduleLayout(map, mode: .time, width: 940)
        let bar = try #require(broad.bars[id])
        #expect(bar.label.width >= 108)
        #expect(!bar.frame.intersects(bar.label))
        let narrow = try ScheduleLayout(map, mode: .time, width: 360)
        #expect(narrow.bars[id]!.label.width >= 108)
        let small = try ScheduleLayout(map, mode: .gantt, width: 212)
        #expect(small.axis.ticks.count >= 2)
        #expect(small.axis.ticks.first?.date == start)
        #expect(small.axis.ticks.last?.date == small.axis.end)
        #expect(small.axis.ticks.first?.label != small.axis.ticks.last?.label)
        let midnight = try #require(ScheduleTime(stamp: "2027-02-08 23:00:00"))
        let over = try ScheduleAxis(
            start: midnight, end: try midnight.adding(12 * 3600), width: 700, options: ScheduleOptions())
        #expect(over.ticks.allSatisfy { $0.label.count > 5 && $0.label.count <= 13 })
        let compact = try ScheduleLayout(map, mode: .gantt, width: 172)
        #expect(compact.axis.ticks.count == 2)
        #expect(compact.axis.ticks.first?.date == start)
    }
}
