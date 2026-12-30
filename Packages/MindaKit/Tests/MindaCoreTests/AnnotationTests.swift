import CoreGraphics
import Foundation
import MindaCore
import Testing

struct AnnotationTests {
    @Test func membershipAndRemoval() throws {
        var map = sampleMap()
        let group = try map.enclose(["c", "b"], title: "North")
        #expect(map.boundaries.first?.members == ["b", "c"])
        try map.setMembers(["b", "d"], of: group)
        let link = try map.connect("b", to: "d", title: "Path")
        #expect(map.connections.first?.id == link)
        #expect(map.connections.first?.appearance != nil)
        let held = map
        #expect(throws: MapError.invalidGraph) { try map.connect("d", to: "d") }
        #expect(throws: MapError.missingIdea) { try map.connect("d", to: "no") }
        #expect(throws: MapError.missingIdea) { try map.enclose([]) }
        #expect(throws: MapError.missingIdea) { try map.setMembers([], of: group) }
        #expect(throws: MapError.missingIdea) { try map.setMembers(["d"], of: "?") }
        #expect(held == map)
        try map.remove(["b"])
        #expect(map.boundaries.first?.members == ["d"])
        #expect(map.connections.isEmpty)
        try map.remove(["d"])
        #expect(map.boundaries.isEmpty)
        _ = try map.index()
    }

    @Test func validateDecorations() throws {
        var map = sampleMap()
        let id = try map.enclose(["a", "b"])
        let link = try map.connect("b", to: "c")
        let good = MapFile(map: map)
        let invalid: [(inout MindMap) throws -> Void] = [
            { $0.boundaries[0].members = [] },
            { $0.boundaries[0].members = ["a", "a"] },
            { $0.boundaries[0].members = ["unknown"] },
            { $0.boundaries[0].padding = -3 },
            { $0.boundaries[0].fillOpacity = 1.1 },
            { $0.boundaries[0].id = link },
            { $0.connections[0].appearance?.opacity = .nan },
            { $0.connections[0].appearance?.startSize = 4000 },
            { $0.connections[0].appearance?.endSize = -1 },
            { $0.connections[0].points = Array(repeating: .zero, count: 4097) },
            { $0.ideas[1].labelOffset = CGPoint(x: CGFloat.infinity, y: 0) },
        ]
        for change in invalid {
            #expect(throws: MapError.invalidGraph) { try good.edited { file in try change(&file.map) } }
        }
        try map.changeBoundary(id) {
            $0.shape = .ellipse; $0.title = "North"
        }
        try map.changeConnection(link) {
            $0.arrowhead = "diamond"; $0.appearance?.route = .orthogonal
        }
        #expect(map.boundaries.first?.shape == .ellipse)
        #expect(map.connections.first?.appearance?.route == .orthogonal)
        try map.removeAnnotation(.connection(link))
        try map.removeAnnotation(.boundary(id))
        #expect(map.boundaries.isEmpty && map.connections.isEmpty)
        #expect(throws: MapError.missingIdea) { try map.removeAnnotation(.boundary(id)) }
        #expect(throws: MapError.missingIdea) { try map.removeAnnotation(.connection(link)) }
        #expect(throws: MapError.missingIdea) { try map.changeConnection("none") { $0.width = 1 } }
        #expect(throws: MapError.missingIdea) { try map.changeBoundary("none") { $0.title = "" } }
    }

    @Test func fragmentRemapsBoundaries() throws {
        var map = sampleMap()
        let id = try map.enclose(["b", "c"], title: "Methods")
        try map.enclose(["a", "b", "d"], title: "Others")
        var file = MapFile(map: map)
        let part = try MapFragment(file, ids: ["b"])
        #expect(part.map.boundaries.map(\.id) == [id])
        let roots = try file.paste(part, into: "d")
        let pasted = try #require(file.map.boundaries.last)
        #expect(pasted.id != id && pasted.members.first == roots.first)
        #expect(pasted.title == "Methods")
        #expect(file.map.boundaries.count == 3)
        try file.validate()
    }

    @Test func editingGuidesAndEnd() throws {
        var map = sampleMap()
        let start = map.idea("b")!.position
        let child = map.idea("c")!.position
        let delta = CGSize(width: 40, height: 30)
        try map.adjustTip("b", by: delta)
        #expect(map.idea("b")?.position == start.offset(by: delta))
        #expect(map.idea("c")?.position == child)
        try map.modify("b") { $0.attributes["relativeControls"] = "true" }
        try map.setGuides([CGPoint(x: 125, y: 40)], on: "b")
        #expect(map.idea("b")?.attributes["relativeControls"] == nil)
        try map.setGuides([], on: "b")
        #expect(map.idea("b")?.guides.isEmpty == true)
        #expect(throws: MapError.invalidGraph) { try map.setGuides([.zero], on: "a") }
        #expect(throws: MapError.invalidGraph) { try map.adjustTip("a", by: delta) }
    }
}
