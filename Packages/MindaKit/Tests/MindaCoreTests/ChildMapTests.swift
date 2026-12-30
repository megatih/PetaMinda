import Foundation
import Testing
import MindaCore

struct ChildMapTests {
    func source() throws -> MapFile {
        var file = MapFile(map: MindMap(title: "Guide", id: "r"))
        file.map.ideas += [
            Idea(id: "a", parent: "r", title: "Wheel"),
            Idea(id: "b", parent: "a", title: "Hub"),
            Idea(id: "c", parent: "a", title: "Rim"),
        ]
        try file.map.connect("a", to: "b")
        try file.map.connect("r", to: "a")
        try file.map.enclose(["a", "b"])
        try file.attach(Data([1]), name: "Lens", to: "r")
        try file.attach(Data([2]), name: "Spokes", to: "b")
        return file
    }

    func split(_ file: MapFile, at id: String = "a") throws -> ChildMap {
        try ChildMap(file, at: id, parentName: "Guide.petaminda", childName: "Wheel.petaminda")
    }

    @Test func separateSubgraph() throws {
        let file = try source()
        let parts = try split(file)
        let child = parts.child
        let parent = parts.parent
        try child.validate()
        try parent.validate()
        #expect(child.map.ideas.count == 3 && child.map.idea("a")?.kind == .central)
        #expect(child.map.idea("a")?.content.links.last?.localID == parts.parentID)
        #expect(child.map.idea("b")?.content == file.map.idea("b")?.content)
        #expect(child.map.connections.map(\.from) == ["a"] && child.map.boundaries.count == 1)
        #expect(parent.map.ideas.map(\.id) == ["r", "a"])
        #expect(parent.map.idea("a")?.content.links.last?.localID == parts.childID)
        #expect(parent.map.connections.map(\.from) == ["r"] && parent.map.boundaries.isEmpty)
        #expect(Set(child.resources.values) == [Data([2])])
        #expect(Set(parent.resources.values) == [Data([1])])
        #expect(file.map.ideas.count == 4 && file.resources.count == 2)
    }

    @Test func crossingRefusal() throws {
        let file = try source()
        for id in ["r", "c", "missing"] {
            #expect(throws: ChildMapError.chooseBranch) { try split(file, at: id) }
        }
        var edges = file
        try edges.map.connect("c", to: "r")
        #expect(throws: ChildMapError.crossing) { try split(edges) }
        var groups = file
        try groups.map.enclose(["r", "c"])
        #expect(throws: ChildMapError.crossing) { try split(groups) }
    }
}
