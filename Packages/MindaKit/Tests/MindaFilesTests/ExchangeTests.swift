import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct ExchangeTests {
    @Test func markupAndLimits() throws {
        let value = "A&B <\"0\">\u{27} café\n雨\t🚲"
        let node = XMLTree("part", ["id": value])
        node.add("text", text: value)
        let data = try node.encoded()
        let back = try XMLTree.read(data)
        #expect(back["id"] == value)
        #expect(back.child("text")?.text == value)
        #expect(throws: MapError.invalidFile) { try XMLTree("a><b").encoded() }
        #expect(throws: MapError.limitExceeded) { try node.encoded(limit: 16) }
    }

    @Test func tagsNotesCommentsTasksAndLinks() throws {
        var file = try IMXExportTests().example()
        let tag = MapTag(name: "Watch", color: "#109487")
        file.map.tags = [tag]
        var detail = IdeaContent()
        detail.tagIDs = [tag.id]
        var span = NoteSpan("One & ")
        span.label.bold = true
        detail.note = MapNote([span, NoteSpan("two < 3\n海")])
        detail.comments = [MapComment("Start here", author: "Ada", date: Date(timeIntervalSince1970: 123))]
        detail.links = [
            MapLink(name: "Site", kind: .web, address: "https://example.org?a=4&b=6"),
            MapLink(name: "Mail", kind: .email, address: "somebody@example.org"),
            MapLink(name: "Private", kind: .file, localID: UUID()),
        ]
        file.map.ideas[1].content = detail
        let start = ScheduleTime(seconds: 1234567890)
        var plan = PlanItem(start: start, finish: try start.adding(600))
        plan.priority = 1
        plan.assignee = "Room 5"
        plan.summary = "Watch & record"
        plan.resources = [ProjectResource("Meter", cost: "£2")]
        file.map.ideas[1].task = plan
        plan.predecessors = [TaskDependency(source: "b", kind: .finishStart)]
        file.map.ideas[2].task = plan
        let copy = try IMXWriter.write(file)
        #expect(copy.notices.contains(.localLinks))
        let reloaded = try IMXReader.read(copy.data)
        let raw = try #require(reloaded.resources["data.xml"])
        let graph = try #require(String(data: raw, encoding: .utf8))
        let bookmark = try #require(detail.links.last?.localID)
        #expect(!graph.contains(bookmark.uuidString))
        let check = try #require(reloaded.map.idea("b")?.content)
        #expect(check.tagIDs == reloaded.map.tags.map(\.id))
        #expect(reloaded.map.tags.first?.name == tag.name)
        #expect(check.comments.first?.text == detail.comments.first?.text)
        #expect(check.comments.first?.author == "Ada")
        #expect(check.links.map(\.address) == detail.links.dropLast().map(\.address))
        #expect(check.note?.text == detail.note?.text && check.note?.spans.first?.label.bold == true)
        #expect(reloaded.map.idea("x")?.task == plan)
    }
}
