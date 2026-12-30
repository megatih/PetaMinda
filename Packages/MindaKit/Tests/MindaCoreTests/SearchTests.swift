import Foundation
import MindaCore
import Testing

struct SearchTests {
    private func sample() throws -> MapFile {
        var file = MapFile(map: MindMap(title: "Weather", id: "r"))
        let tag = MapTag(name: "Coast", group: "Region")
        file.map.tags = [tag]
        var cloud = Idea(id: "a", parent: "r", title: "Cloud study")
        cloud.content.note = MapNote("Café notes near 水")
        cloud.content.comments = [MapComment("Flood check", author: "Ari")]
        cloud.content.links = [MapLink(name: "Atlas", kind: .web, address: "https://example.org/mapping")]
        cloud.content.tagIDs = [tag.id]
        cloud.icons = ["places.nature"]
        cloud.collapsed = true
        var sun = Idea(id: "b", parent: "a", title: "Sunset")
        sun.content.links = [MapLink(name: "Mail", kind: .email, address: "s@example.org")]
        var water = Idea(id: "water", parent: "r", title: "水")
        water.isHidden = true
        water.content.links = [MapLink(name: "Photo", kind: .file, localID: UUID())]
        file.map.ideas += [cloud, sun, water]
        try file.attach(Data([2]), name: "Guide.pdf", to: "b")
        try file.attach(Data([1]), name: "Gust.wav", to: "water", audio: true)
        try file.insertPicture(Data([1]), size: CGSize(width: 40, height: 30), placement: .attached("a"))
        file.map.pictures[0].caption = "Storm"
        return file
    }

    @Test func searchAllContent() throws {
        let file = try sample()
        let map = file.map
        var query = MapSearch("水")
        #expect(try map.find(query).map(\.id) == ["a", "water"])
        query.field = .title
        #expect(try map.find(query).map(\.id) == ["water"])
        for (field, text, id): (SearchField, String, String) in [
            (.notes, "cafe", "a"), (.comments, "Ari", "a"), (.tags, "Coast", "a"), (.icons, "places.nature", "a"),
            (.web, "mapping", "a"), (.email, "@example", "b"), (.files, "Photo", "water"),
            (.attachments, "pdf", "b"),
            (.pictures, "Storm", "a"), (.audio, "gust", "water"), (.links, "Mail", "b"),
        ] {
            var find = MapSearch(text)
            find.field = field
            #expect(try map.find(find).map(\.id) == [id])
        }
        query = MapSearch("sun")
        query.matchCase = true
        #expect(try map.find(query).isEmpty)
        query.matchCase = false
        query.wholeWord = true
        #expect(try map.find(query).isEmpty)
        query.text = "sunset"
        #expect(try map.find(query).count == 1)
        query = MapSearch("^(sun|wea)")
        query.regex = true
        #expect(try map.find(query).map(\.id) == ["r", "b"])
        query.text = "[broken"
        #expect(throws: SearchError.invalidPattern) { try map.find(query) }
        query.text = String(repeating: "x", count: 800)
        #expect(throws: SearchError.invalidPattern) { try map.find(query) }
        #expect(try map.find(MapSearch()).isEmpty)
    }
    @Test func filteringAndRollback() throws {
        let file = try sample()
        var query = MapSearch()
        query.rules = [SearchRule(.tags, .equals, "Coast"), SearchRule(.title, .startsWith, "Sun")]
        #expect(try file.map.find(query).isEmpty)
        query.matchAny = true
        #expect(try file.map.find(query).map(\.id) == ["a", "b"])
        query.matchAny = false
        query.rules = [
            SearchRule(.notes, .present), SearchRule(.title, .notEqual, "Sunset"), SearchRule(.email, .absent),
        ]
        #expect(try file.map.find(query).map(\.id) == ["a"])
        query.rules = [SearchRule(.comments, .contains, "check")]
        let preset = SavedFilter(name: "Review", search: query)
        var saved = file
        saved.map.savedFilters = [preset]
        #expect(try JSONDecoder().decode(MindMap.self, from: JSONEncoder().encode(saved.map)) == saved.map)
        #expect(throws: MapError.invalidGraph) { try file.edited { $0.map.savedFilters = [preset, preset] } }
        for (mode, ids): (FilterMode, [String]) in [
            (.showParents, ["r", "a"]), (.showChildren, ["a", "b"]), (.hideParents, ["b", "water"]),
            (.hideChildren, ["r", "water"]),
        ] {
            let result = try file.filter(["a"], mode: mode)
            #expect(try result.map.index().visible == ids)
            try result.validate()
            #expect(try file.map.index().visible == ["r", "a"])
        }
        #expect(throws: SearchError.noResults) { try file.filter([], mode: .showParents) }
        let hidden = try file.revealing(["b", "water"])
        #expect(try hidden.map.index().visible.count == 4)
        #expect(file.map.idea("a")?.collapsed == true)
        var map = file.map
        let before = map
        #expect(throws: MapError.limitExceeded) {
            try map.replaceTitles(
                "u", with: String(repeating: "@", count: 1_048_576), in: ["b", "a"], matchCase: false)
        }
        #expect(map == before)
        try map.replaceTitles("s", with: "Z", in: ["b", "a"], matchCase: true)
        #expect(map.idea("b")?.title == "SunZet")
        #expect(map.idea("a")?.title == "Cloud Ztudy")
        try map.replaceTitles("Su", with: "Sun", in: ["b"], matchCase: false)
        #expect(map.idea("b")?.title == "SunnZet")
    }
}
