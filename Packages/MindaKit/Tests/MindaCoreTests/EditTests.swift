import CoreGraphics
import Foundation
import Testing
@testable import MindaCore

struct EditTests {
    @Test func transactionRollback() throws {
        let file = MapFile(map: sampleMap())
        let next = try file.edited { $0.map.ideas[0].title = "Changed" }
        #expect(next.map.title == "Changed")
        #expect(file.map.title == "Research")
        #expect(throws: MapError.invalidGraph) {
            try file.edited { $0.map.ideas[2].parent = "c" }
        }
        #expect(throws: MapError.missingIdea) {
            try file.edited { try $0.map.modify("absent") { $0.title = "Fail" } }
        }
        #expect(file.map.ideas[2].parent == "b")
    }

    @Test func connectedMoveAndDelete() throws {
        var map = sampleMap()
        map.ideas[2].guides = [CGPoint(x: 384, y: 23)]
        map.ideas[1].sourcePoint = CGPoint(x: 12, y: 10)
        map.ideas[1].targetPoint = CGPoint(x: 91, y: 6)
        map.connections = [Connection(from: "d", to: "c")]
        map.pictures = [Picture(owner: "c", key: "handle", frame: CGRect(x: 2, y: 1, width: 13, height: 8))]
        try map.translate(["b", "c"], by: CGSize(width: 10, height: -5))
        #expect(map.idea("b")?.position == CGPoint(x: 255, y: 45))
        #expect(map.idea("c")?.position == CGPoint(x: 440, y: -5))
        #expect(map.idea("b")?.sourcePoint == CGPoint(x: 12, y: 10))
        #expect(map.idea("b")?.targetPoint == CGPoint(x: 101, y: 1))
        #expect(map.idea("c")?.guides.first == CGPoint(x: 394, y: 18))
        #expect(map.idea("d")?.position.x == -250)
        #expect(throws: MapError.lastRoot) { try map.remove(["a"]) }
        try map.remove(["b"])
        #expect(map.ideas.map(\.id) == ["a", "d"])
        #expect(map.connections.isEmpty)
        #expect(map.pictures.isEmpty)
        #expect(throws: MapError.missingIdea) { try map.remove(["missing"]) }
        #expect(throws: MapError.missingIdea) { try map.translate(["missing"], by: .zero) }
    }

    @Test func growAndEdit() throws {
        var map = MindMap()
        let root = map.ideas[0].id
        let left = try map.add(to: root, title: "One", at: CGPoint(x: -300, y: 5))
        let box = try map.add(to: left, kind: .box, title: "Two")
        let right = try map.add(to: root, title: "Three")
        #expect(try map.index().depth[box] == 2)
        #expect(try #require(map.idea(box)).position.x < -300)
        #expect(try #require(map.idea(right)).position.x > 0)
        #expect(map.idea(box)?.style.ink == map.idea(left)?.style.ink)
        #expect(map.idea(box)?.size.width ?? 0 > 0)
        try map.modify(right) { $0.title = "Four" }
        #expect(map.idea(right)?.title == "Four")
        #expect(throws: MapError.missingIdea) { try map.add(to: "bad", title: "") }
    }
}
