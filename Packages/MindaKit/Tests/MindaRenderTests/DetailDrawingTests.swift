import CoreGraphics
import Foundation
import MindaCore
import Testing
@testable import MindaRender

struct DetailDrawingTests {
    @Test func contentIsVisibleAndInteractive() throws {
        var file = MapFile(map: MindMap(title: "Pocket guide", id: "root"))
        let root = "root"
        let plain = try MapScene(file).png()
        let tag = MapTag(name: "Travel", color: "#3770C8")
        file.map.tags = [tag]
        try file.map.setTag(tag.id, on: [root], enabled: true)
        try file.map.modify(root) {
            $0.content.comments = [MapComment("Road closure")]
            $0.content.note = MapNote("Food")
            $0.content.links = [MapLink(name: "Town", kind: .web, address: "https://example.org")]
        }
        try file.attach(Data([1]), name: "Ticket.txt", to: root)
        try file.attach(Data([2]), name: "Sounds.wav", to: root, audio: true)
        let scene = try MapScene(file)
        #expect(scene.details.count == 6)
        for detail in scene.details {
            #expect(detail.owner == root)
            #expect(scene.bounds.contains(detail.frame))
            #expect(!detail.frame.intersects(try #require(scene.regions[root])))
            #expect(scene.detail(at: CGPoint(x: detail.frame.midX, y: detail.frame.midY)) == detail)
            #expect(!scene.details.contains { $0 != detail && $0.frame.intersects(detail.frame) })
        }
        #expect(scene.detail(at: .zero) == nil)
        #expect(try scene.png() != plain)
        file.map.hiddenDetails = Set(DetailKind.allCases)
        let hidden = try MapScene(file)
        #expect(hidden.details.isEmpty)
        #expect(try hidden.png() == plain)
        #expect(file.map.ideas[0].content.hasDetails)
    }
}

extension DetailDrawingTests {
    @Test func taskTimelineVisibility() throws {
        var file = MapFile(map: MindMap(title: "Calendar", id: "r"))
        let baseline = try MapScene(file).png()
        try file.map.schedule(
            PlanItem(start: ScheduleTime(seconds: 0), finish: ScheduleTime(seconds: 50)), on: "r")
        let scene = try MapScene(file)
        #expect(scene.details.map(\.kind) == [.tasks])
        #expect(try scene.png() != baseline)
        file.map.hiddenDetails.insert(.tasks)
        #expect(try MapScene(file).png() == baseline)
        #expect(file.map.ideas.first?.task != nil)
    }
}
