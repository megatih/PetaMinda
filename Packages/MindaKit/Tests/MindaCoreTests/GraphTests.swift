import CoreGraphics
import Foundation
import Testing
@testable import MindaCore

func sampleMap() -> MindMap {
    var map = MindMap(title: "Research", id: "a")
    map.ideas.append(Idea(id: "b", parent: "a", title: "β", position: CGPoint(x: 245, y: 50)))
    map.ideas.append(Idea(id: "c", parent: "b", title: "東京", position: CGPoint(x: 430, y: 0)))
    map.ideas.append(Idea(id: "d", parent: "a", title: "δ", position: CGPoint(x: -250, y: 50)))
    return map
}

struct GraphTests {
    @Test func orderedForestAndVisibility() throws {
        var map = sampleMap()
        map.ideas.append(Idea(id: "e", title: "Second"))
        map.ideas[1].collapsed = true
        map.ideas[3].order = -1
        map.connections = [Connection(from: "d", to: "c")]
        let index = try map.index()
        #expect(index.roots == ["a", "e"])
        #expect(index.children["a"] == ["d", "b"])
        #expect(index.depth["c"] == 2)
        #expect(index.descendants(of: ["b", "c"]) == ["b", "c"])
        #expect(index.visible == ["a", "d", "b", "e"])
        #expect(map.idea("c")?.title == "東京")
        #expect(map.idea("no") == nil)
    }

    @Test func malformed() {
        let original = sampleMap()
        func rejects(_ change: (inout MindMap) -> Void) {
            var bad = original
            change(&bad)
            #expect(throws: MapError.self) { _ = try bad.index() }
        }
        rejects { $0.ideas.removeAll() }
        rejects { $0.ideas[0].id = "" }
        rejects { $0.ideas[0].id = "b" }
        rejects { $0.ideas[0].position.x = .infinity }
        rejects { $0.ideas[1].size.height = -1 }
        rejects { $0.ideas[2].parent = "bad" }
        rejects { $0.ideas[1].parent = "c" }
        rejects { $0.ideas[1].parent = "b" }
        rejects { $0.ideas[1].incomingID = nil }
        rejects { $0.ideas[1].incomingID = "a" }
        rejects { $0.ideas[1].guides = [CGPoint(x: CGFloat.nan, y: 1)] }
        rejects { $0.connections.append(Connection(from: "b", to: "bad")) }
        rejects { $0.connections.append(Connection(from: "a", to: "a")) }
        rejects { $0.pictures.append(Picture(owner: "z", key: "k", frame: .zero)) }
        rejects { $0.ideas[0].style.fontSize = 0 }
        rejects { $0.theme.widths = [] }
        #expect(MapError.invalidGraph.errorDescription != nil)
        #expect(MapError.missingIdea.errorDescription != nil)
        #expect(MapError.lastRoot.errorDescription != nil)
        #expect(MapError.invalidFile.errorDescription != nil)
        #expect(MapError.unsupportedVersion.errorDescription != nil)
        #expect(MapError.limitExceeded.errorDescription != nil)
        #expect(MapError.missingResource.errorDescription != nil)
    }

    @Test func deepTreeDoesNotRecurse() throws {
        var map = MindMap(title: "Start", id: "0")
        for i in 1..<10_000 {
            map.ideas.append(Idea(id: String(i), parent: String(i - 1), title: "Next"))
        }
        let index = try map.index()
        #expect(index.visible.count == 10_000)
        #expect(index.depth["9999"] == 9999)
    }

    @Test func validateAssets() throws {
        var file = MapFile(map: sampleMap())
        file.map.pictures = [Picture(owner: "a", key: "data/42", frame: CGRect(x: 0, y: 0, width: 10, height: 20))]
        #expect(throws: MapError.missingResource) { try file.validate() }
        file.resources["data/42"] = Data([0, 255])
        try file.validate()
        file.map.ideas[0].imageKey = "data/7"
        #expect(throws: MapError.missingResource) { try file.validate() }
        file.resources["data/7"] = Data([0])
        try file.validate()
        #expect(file.map.title == "Research")
    }
}
