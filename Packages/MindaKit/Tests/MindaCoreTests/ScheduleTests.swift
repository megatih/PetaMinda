import MindaCore
import Foundation
import Testing

struct ScheduleTests {
    func map(_ count: Int = 4) -> MindMap {
        var map = MindMap(title: "Festival", id: "root")
        for i in 1...count { map.ideas.append(Idea(id: "t\(i)", parent: "root", title: "Phase \(i)")) }
        return map
    }
    func time(_ value: Int) -> ScheduleTime { ScheduleTime(seconds: value) }
    func task(_ start: Int, _ end: Int) -> PlanItem { PlanItem(start: time(start), finish: time(end)) }

    @Test func wallTimeRoundTrip() throws {
        let leap = try #require(ScheduleTime(stamp: "2028-02-29 23:59:59"))
        #expect(leap.stamp == "2028-02-29 23:59:59")
        #expect(try leap.adding(1).stamp == "2028-03-01 00:00:00")
        let first = try #require(ScheduleTime(stamp: "1968-05-05 01:00:59"))
        #expect(first.seconds < 0 && first.stamp == "1968-05-05 01:00:59")
        for invalid in [
            "2027-02-29 12:00:00", "2027-13-01 12:00:00", "2017-11-05 25:30:00", "bad date", "2025-01-01 10:0:05",
            "2026-03-02 11:00:74",
        ] {
            #expect(ScheduleTime(stamp: invalid) == nil)
        }
        #expect(throws: ScheduleError.invalidTime) { try leap.adding(.max) }
        #expect(throws: ScheduleError.invalidTime) { try time(ScheduleTime.maximum).adding(1) }
        let timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3600))
        let here = ScheduleTime.local(Date(timeIntervalSince1970: 0), zone: timeZone)
        #expect(here.stamp == "1970-01-01 08:00:00")
        #expect(try JSONDecoder().decode(ScheduleTime.self, from: JSONEncoder().encode(here)) == here)
    }

    @Test func allFourConstraints() throws {
        for (mode, start) in [
            (DependencyKind.finishStart, 400), (.startStart, 200), (.startFinish, 130), (.finishFinish, 330),
        ] {
            var plan = map()
            try plan.schedule(task(200, 400), on: "t1")
            try plan.schedule(task(20, 90), on: "t2")
            try plan.addDependency(from: "t1", to: "t2", kind: mode)
            let manual = try ScheduleNetwork(plan)
            #expect(manual.conflicts == ["t2"] && plan.idea("t2")?.task?.start.seconds == 20)
            try plan.autoSchedule(true)
            #expect(plan.idea("t2")?.task?.start.seconds == start)
            #expect(plan.idea("t2")?.task?.duration == 70)
            #expect(try ScheduleNetwork(plan).conflicts.isEmpty)
            try plan.changeTasks(["t1"]) { try $0.shift(60) }
            #expect(plan.idea("t2")?.task?.start.seconds == start + 60)
            try plan.changeTasks(["t1"]) { try $0.shift(-40) }
            #expect(plan.idea("t2")?.task?.start.seconds == start + 60)
            try plan.autoSchedule(false)
            try plan.removeDependency(from: "t1", to: "t2")
            #expect(plan.idea("t2")?.task?.predecessors.isEmpty == true)
        }
    }

    @Test func constraintsAndRejection() throws {
        var plan = map()
        for i in 1...4 { try plan.schedule(task(30 * i, 30 * i + 15), on: "t\(i)") }
        try plan.autoSchedule(true)
        try plan.addDependency(from: "t1", to: "t2", lag: 20)
        try plan.addDependency(from: "t4", to: "t2", kind: .finishFinish, lag: 7)
        try plan.addDependency(from: "t2", to: "t3")
        #expect(plan.idea("t2")?.task?.finish.seconds == 142)
        #expect(plan.idea("t3")?.task?.start.seconds == 142)
        let before = plan
        #expect(throws: ScheduleError.cycle) { try plan.addDependency(from: "t3", to: "t1") }
        #expect(throws: ScheduleError.invalidDependency) { try plan.addDependency(from: "t1", to: "t1") }
        #expect(throws: ScheduleError.invalidDependency) { try plan.addDependency(from: "t1", to: "t2") }
        #expect(throws: ScheduleError.invalidDependency) { try plan.addDependency(from: "root", to: "t2") }
        #expect(throws: ScheduleError.invalidDependency) { try plan.addDependency(from: "t1", to: "root") }
        #expect(throws: MapError.missingIdea) { try plan.schedule(task(0, 0), on: "absent") }
        #expect(throws: ScheduleError.invalidTime) { try plan.schedule(task(40, 35), on: "t2") }
        #expect(throws: ScheduleError.invalidTask) { try plan.changeTasks(["t2", "t3"]) { $0.progress = 105 } }
        #expect(throws: ScheduleError.invalidTime) {
            try plan.changeTasks(["t4"]) { $0.finish = time(ScheduleTime.maximum) }
        }
        #expect(plan == before)
        try plan.unschedule(["t2"])
        #expect(plan.idea("t2")?.task == nil && plan.idea("t3")?.task?.predecessors.isEmpty == true)
        #expect(try ScheduleNetwork(plan).order.count == 3)
    }

    @Test func taskKindsAndProgress() throws {
        var entry = task(0, 0)
        #expect(entry.kind == .milestone && entry.duration == 0)
        try entry.convert(to: .task)
        #expect(entry.duration == 86400 && entry.kind == .task)
        try entry.resize(seconds: 3600)
        try entry.shift(50)
        #expect(entry.start.seconds == 50 && entry.finish.seconds == 3650)
        #expect(throws: ScheduleError.invalidTime) { try entry.resize(seconds: -1) }
        entry.setStatus(.complete)
        #expect(entry.progress == 100)
        entry.setProgress(56)
        #expect(entry.status == .none)
        entry.setStatus(.blocked)
        entry.advanceProgress()
        #expect(entry.progress == 60 && entry.status == .blocked)
        entry.setProgress(100)
        entry.advanceProgress()
        #expect(entry.status == .none && entry.progress == 0)
        try entry.convert(to: .lane)
        #expect(entry.kind == .lane && entry.duration == 0)
        try entry.convert(to: .milestone)
        #expect(entry.kind == .milestone && entry.finish == entry.start)
        try entry.resize(seconds: 60)
        #expect(entry.kind == .task)
        try entry.resize(seconds: 0)
        #expect(entry.kind == .milestone)
    }

    @Test func fragmentsAndProjections() throws {
        var plan = map(3)
        try plan.reparent("t2", to: "t1")
        try plan.reparent("t3", to: "t2")
        for i in 1...3 { try plan.schedule(task(i, i + 1), on: "t\(i)") }
        try plan.addDependency(from: "t1", to: "t2")
        try plan.addDependency(from: "t2", to: "t3")
        let source = MapFile(map: plan)
        let fragment = try MapFragment(source, ids: ["t2"])
        #expect(fragment.map.idea("t2")?.task?.predecessors == [])
        #expect(fragment.map.idea("t3")?.task?.predecessors.first?.source == "t2")
        var other = MapFile()
        let ids = try other.paste(fragment, into: nil)
        let last = try #require(other.map.ideas.last)
        #expect(last.task?.predecessors.first?.source == ids.first && last.id != "t3")
        #expect(try source.filter(["t3"], mode: .showChildren).map.idea("t3")?.task?.predecessors == [])
        try plan.addDependency(from: "t1", to: "t3")
        #expect(throws: ChildMapError.crossing) {
            try ChildMap(MapFile(map: plan), at: "t2", parentName: "Parent", childName: "Child")
        }
        try plan.removePreservingChildren(["t2"])
        #expect(try ScheduleNetwork(plan).order.count == 2)
        #expect(plan.idea("t3")?.task?.predecessors.map(\.source) == ["t1"])
        try plan.remove(["t1"])
        #expect(try ScheduleNetwork(plan).order.isEmpty)
    }

    @Test func longScheduleUsesIteration() throws {
        var plan = map(2000)
        for i in 1...2000 {
            var item = task(0, 60)
            if i > 1 { item.predecessors = [TaskDependency(source: "t\(i-1)")] }
            plan.ideas[i].task = item
        }
        try plan.autoSchedule(true)
        #expect(plan.ideas.last?.task?.finish.seconds == 120000)
        #expect(try ScheduleNetwork(plan).conflicts.isEmpty)
        plan.ideas[1].task?.predecessors = [TaskDependency(source: "t2000")]
        #expect(throws: ScheduleError.cycle) { try plan.index() }
    }
}

extension ScheduleTests {
    @Test func fieldsAndRules() throws {
        var plan = map()
        var item = task(61, 125)
        item.priority = 10
        item.setStatus(.onTrack)
        item.assignee = "North crew"
        item.resources = [ProjectResource("Compost", cost: "30")]
        item.notes = "Set up shade"
        item.setProgress(70)
        try plan.schedule(item, on: "t1")
        try plan.schedule(task(0, 0), on: "t2")
        var query = MapSearch("Shade")
        query.field = .tasks
        #expect(try plan.find(query).map(\.id) == ["t1"])
        for (field, text) in [
            (SearchField.assignee, "crew"), (.resources, "compost"), (.startDate, "00:01"), (.dueDate, "00:02"),
            (.status, "on track"),
        ] {
            query.field = field
            query.text = text
            #expect(try plan.find(query).map(\.id) == ["t1"])
        }
        query.text = ""
        query.rules = [SearchRule(.completion, .atLeast, "66"), SearchRule(.priority, .atLeast, "9")]
        #expect(try plan.find(query).map(\.id) == ["t1"])
        query.rules = [SearchRule(.dueDate, .atMost, "1970-01-01")]
        #expect(try plan.find(query).map(\.id) == ["t1", "t2"])
        query.rules = [SearchRule(.startDate, .atLeast, "1970-01-01 00:01:00")]
        #expect(try plan.find(query).map(\.id) == ["t1"])
        query.rules = [SearchRule(.priority, .atMost, "0")]
        #expect(try plan.find(query).map(\.id) == ["t2"])
        query.rules = [SearchRule(.priority, .atLeast, "invalid")]
        #expect(throws: SearchError.invalidComparison) { try plan.find(query) }
        query.rules = [SearchRule(.startDate, .atMost, "1970-02-31")]
        #expect(throws: SearchError.invalidComparison) { try plan.find(query) }
    }
}
