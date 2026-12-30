import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Testing

struct ScheduleDrawingTests {
    func sample(_ count: Int = 30) throws -> MindMap {
        var map = MindMap(title: "Garden", id: "root")
        let start = ScheduleTime(seconds: 1_800_000_000)
        var lane = PlanItem(start: start, finish: start)
        try lane.convert(to: .lane)
        try map.schedule(lane, on: "root")
        for i in 0..<count {
            let first = try start.adding(i * 3600)
            var plan = PlanItem(
                start: first, finish: try first.adding(i % 3 == 0 ? 0 : (i % 2 == 0 ? 20 : 40_000)))
            plan.assignee = "Taylor"
            plan.resources = [ProjectResource("Tripod", cost: "20")]
            plan.setProgress(Double(i * 9 % 100))
            plan.setStatus(TaskStatus.allCases[i % 5])
            var job = Idea(id: String(i), parent: "root", title: i % 2 == 0 ? "Planting test \(i)" : "アート・デザイン 🌱")
            job.task = plan
            map.ideas.append(job)
        }
        try map.addDependency(from: "1", to: "2")
        try map.connect("2", to: "3")
        return map
    }

    @Test func sharedRenderer() throws {
        let map = try sample()
        let board = try ScheduleScene(map, mode: .time, width: 800)
        let gantt = try ScheduleScene(map, mode: .gantt, width: 800)
        #expect(board.layout.lanes.count == 1 && board.layout.bars.count == 30)
        #expect(board.layout.conflicts == ["2"])
        #expect(board.description(of: "1").contains("Taylor") && board.description(of: "1").contains("Tripod"))
        #expect(board.description(of: "2").lowercased().contains("conflict"))
        let a = try board.png()
        let b = try gantt.png()
        let c = try gantt.png(tableOnly: true)
        let picture = try #require(MapImage.decode(a))
        #expect(
            picture.width == 800 && picture.height == Int(board.layout.bounds.height + ScheduleScene.headerHeight))
        #expect(try #require(MapImage.decode(b)).width > 800)
        #expect(try #require(MapImage.decode(c)).width > 600)
        #expect(a != b && b != c)
        #expect(try board.png() == a)
        #expect(throws: ScheduleError.range) { try board.png(tableOnly: true) }
        let selected = try ScheduleScene(map, mode: .gantt, width: 360, only: ["2", "3"])
        #expect(selected.layout.rows.map(\.id) == ["2", "3"])
        #expect(selected.layout.bars.count == 2 && selected.layout.arrows.isEmpty)
        #expect(throws: MapError.missingIdea) { try ScheduleScene(map, mode: .time, width: 450, only: []) }
    }

    @Test func printableReportAndLimits() throws {
        let map = try sample(45)
        let board = try ScheduleScene(map, mode: .gantt, width: ScheduleScene.pageChartWidth)
        let pdf = try board.report(title: "Staging")
        let document = try #require(CGDataProvider(data: pdf as CFData).flatMap { CGPDFDocument($0) })
        #expect(document.numberOfPages == 4)
        let bounds = try #require(document.page(at: 2)).getBoxRect(.mediaBox)
        #expect(bounds.width > bounds.height && bounds.width == 842)
        #expect(throws: ScheduleError.range) { try ScheduleScene(map, mode: .gantt, width: 18_000).png() }
        #expect(throws: ScheduleError.range) { try ScheduleScene(try sample(500), mode: .gantt, width: 360).png() }
        let empty = try ScheduleScene(MindMap(), mode: .time, width: 180)
        #expect(try MapImage.decode(empty.png()) != nil)
        #expect(throws: ScheduleError.range) { try empty.report(title: "Empty") }
    }
}
