import Foundation
import Testing
@testable import MindaCore

struct DesignTests {
    private func sample() throws -> MindMap {
        var map = MindMap(title: "Fieldwork", id: "root")
        let west = try map.add(to: "root", title: "Site")
        let bird = try map.add(to: west, kind: .box, title: "Heron")
        let east = try map.add(to: "root", title: "Visits")
        try map.modify(west) { item in
            item.pinned = true
            item.guides = [CGPoint(x: 2, y: 4)]
            item.icons = ["Star"]
            item.labelOffset = CGPoint(x: 0, y: 10)
        }
        try map.modify(bird) { idea in idea.labelRuns = [LabelRun(idea.title, style: idea.style)] }
        try map.connect(west, to: bird, title: "Here")
        try map.connect(west, to: east)
        try map.enclose([west, bird], title: "Key")
        return map
    }

    @Test func catalog() throws {
        let list = DesignCatalog.themes
        #expect(list.count >= 38)
        #expect(DesignCatalog.colors.count >= 44)
        #expect(DesignCatalog.types.count >= 27)
        #expect(DesignCatalog.graphics.count >= 16)
        #expect(DesignCatalog.layouts.count >= 9)
        #expect(Set(list.map(\.name)).count == list.count)
        #expect(Set(DesignCatalog.colors.map(\.branches)).count == DesignCatalog.colors.count)
        for design in list {
            let original = try sample()
            var map = original
            try map.apply(design)
            #expect(map.theme.name == design.name && map.theme.paper == design.colors.paper)
            #expect(map.ideas.map(\.position) == original.ideas.map(\.position))
            #expect(map.ideas.map(\.guides) == original.ideas.map(\.guides))
            #expect(map.ideas.map(\.icons) == original.ideas.map(\.icons))
            #expect(map.ideas.map(\.title) == original.ideas.map(\.title))
            #expect(map.ideas.map(\.labelOffset) == original.ideas.map(\.labelOffset))
            #expect(map.ideas[1].pinned)
            #expect(map.boundaries[0].shape == design.graphics.boundary)
            #expect(map.connections[0].appearance?.endSize == design.graphics.markerSize)
            let caption = try #require(map.connections[0].appearance?.labelStyle)
            #expect(DesignColors.contrast(caption.text, caption.fill) >= 4.5)
            let group = map.boundaries[0].labelStyle
            #expect(DesignColors.contrast(group.text, group.fill) >= 4.5)
            #expect(map.ideas[2].labelRuns?.first?.family == design.type.body)
            #expect(map.ideas[2].labelRuns?.first?.color == map.ideas[2].style.text)
            #expect(map.arrangement.spacing == design.layout.spacing)
            #expect(MapDesign.current(map) == design)
            for idea in map.ideas {
                let background = idea.kind == .branch ? map.theme.paper : idea.style.fill
                #expect(DesignColors.contrast(idea.style.text, background) >= 4.5)
            }
            let copy = try JSONDecoder().decode(MindMap.self, from: JSONEncoder().encode(map))
            #expect(map == copy)
            _ = try copy.index()
        }
    }

    @Test func inheritAndIsolate() throws {
        let original = try sample()
        var map = original
        let design = try #require(DesignCatalog.themes.last)
        try map.apply(design, parts: [.type])
        #expect(map.theme.palette == original.theme.palette && map.theme.paper == original.theme.paper)
        #expect(map.connections[0].ink == original.connections[0].ink)
        #expect(map.arrangement == original.arrangement)
        let added = try map.add(to: "root", title: "New")
        #expect(map.idea(added)?.style.fontFamily == design.type.heading)
        let leaf = try map.add(to: added, title: "Leaf")
        #expect(map.idea(leaf)?.style.fontFamily == design.type.body)
        #expect(map.idea(leaf)?.style.ink == map.idea(added)?.style.ink)
        try map.apply(design)
        let second = try map.addRoot(at: CGPoint(x: -500, y: 400))
        let relation = try map.connect(second, to: added)
        let outline = try map.enclose([second])
        #expect(map.idea(second)?.style.fontSize == design.type.titleSize)
        #expect(map.connections.first { $0.id == relation }?.appearance?.route == design.graphics.route)
        #expect(map.boundaries.first { $0.id == outline }?.shape == design.graphics.boundary)
        #expect(map.ideas[1].style.ink == map.ideas[2].style.ink)
        #expect(map.ideas[1].style.ink != map.ideas[3].style.ink)
    }

    @Test func partialSelection() throws {
        let original = try sample()
        let first = original.ideas[1].id
        var map = original
        var chosen = MapDesign.current(map)
        chosen.colors.branches = ["#084C65", "#209D8A"]
        chosen.graphics.route = .straight
        chosen.graphics.end = .diamond
        chosen.graphics.boundary = .cloud
        chosen.type.body = "Georgia"
        try map.apply(chosen, parts: [.colors, .graphics, .type], to: [first], descendants: true)
        #expect(map.theme == original.theme && map.arrangement == original.arrangement)
        #expect(map.ideas[0] == original.ideas[0] && map.ideas[3] == original.ideas[3])
        #expect(map.ideas[1].style.ink == "#084C65" && map.ideas[2].style.ink == "#084C65")
        #expect(map.connections[1] == original.connections[1])
        #expect(map.connections[0].appearance?.route == .straight)
        #expect(map.connections[0].arrowhead == "diamond")
        #expect(map.boundaries[0].shape == .cloud)
        let prior = map
        #expect(throws: MapError.missingIdea) { try map.apply(chosen, parts: [.type], to: ["no such idea"]) }
        #expect(throws: MapError.invalidGraph) { try map.apply(chosen, parts: [.layout], to: [first]) }
        #expect(throws: MapError.invalidGraph) { try map.apply(chosen, parts: []) }
        #expect(map == prior)
    }

    @Test func styledLabels() throws {
        var idea = Idea(title: "Sea bird")
        var first = idea.style, second = idea.style
        first.italic = true
        second.bold = true
        second.text = "#2A7A34"
        idea.labelRuns = [LabelRun("Sea ", style: first), LabelRun("bird", style: second)]
        idea.richTitle = "<i>Sea </i><b>bird</b>"
        idea.formatTitle {
            $0.fontFamily = "Georgia"; $0.fontSize = 17
        }
        let runs = try #require(idea.labelRuns)
        #expect(runs[0].italic && runs[1].bold && runs[1].color == second.text)
        #expect(runs.allSatisfy { $0.family == "Georgia" && $0.size == 17 })
        #expect(idea.richTitle == nil && idea.title == "Sea bird")
        idea.formatTitle { $0.text = "#777777" }
        #expect(idea.labelRuns?.allSatisfy { $0.color == "#777777" } == true)
    }

    @Test func invalidDesign() throws {
        let original = try sample()
        var map = original
        var design = MapDesign.current(original)
        design.graphics.widths = []
        #expect(throws: MapError.invalidGraph) { try map.apply(design) }
        design = MapDesign.current(original)
        design.colors.branches = ["#ZZ1200"]
        #expect(throws: MapError.invalidGraph) { try map.apply(design) }
        design = MapDesign.current(original)
        design.type.bodySize = .infinity
        #expect(throws: MapError.invalidGraph) { try map.apply(design) }
        design = MapDesign.current(original)
        design.layout.spacing = 0
        #expect(throws: MapError.invalidGraph) { try map.apply(design) }
        #expect(map == original)
    }
}
