import Foundation
import Testing
import MindaCore

struct DiagramTests {
    @Test func optionalFieldsAndIdentity() throws {
        var map = MindMap(title: "Community", id: "main")
        let empty = try JSONEncoder().encode(map)
        #expect(!String(decoding: empty, as: UTF8.self).contains("diagram"))
        #expect(try JSONDecoder().decode(MindMap.self, from: empty).diagrams == DiagramOptions())
        map.ideas += [
            Idea(id: "a", parent: "main", title: "Water"), Idea(id: "b", parent: "a", title: "Reservoir"),
        ]
        let positions = map.ideas.map(\.position)
        try map.applyDiagram(["a", "b"]) {
            $0.card = .list; $0.small = true; $0.fill = "#E08734"
        }
        try map.applyDiagram(["a"]) {
            $0.boardOffset = CGSize(width: 23, height: 12); $0.webOffset = CGSize(width: -2, height: 3);
            $0.vertical = true; $0.subtitle = "水"; $0.importance = 3.5
        }
        map.diagrams.compact = true
        map.diagrams.webCurves = false
        map.diagrams.webImages = false
        map.diagrams.webPaper = .slate
        map.diagrams.business = true
        map.diagrams.autoExpand = false
        let original = MapFile(map: map)
        let result = try JSONDecoder().decode(MindMap.self, from: JSONEncoder().encode(map))
        #expect(result == map)
        #expect(result.ideas.map(\.position) == positions)
        #expect(result.idea("a")?.diagram.subtitle == "水")
        #expect(result.ideas[1].diagram.card == .list && result.ideas[2].diagram.small)
        var fresh = MapFile()
        let copied = try fresh.paste(MapFragment(original, ids: ["a"]), into: nil)
        #expect(fresh.map.idea(copied[0])?.diagram == map.idea("a")?.diagram)
        try map.resetDiagramPositions(.brainstorm)
        #expect(map.ideas[1].diagram.boardOffset == .zero && map.ideas[1].diagram.webOffset != .zero)
        try map.resetDiagramPositions(.web)
        #expect(map.ideas[1].diagram.webOffset == .zero && map.ideas[1].diagram.importance == 3.5)
        try map.resetDiagramPositions(.radial)
        #expect(map.ideas[1].diagram.importance == 1)
        #expect(throws: MapError.invalidGraph) { try map.resetDiagramPositions(.groups) }
        #expect(throws: MapError.missingIdea) { try map.applyDiagram(["b", "unknown"]) { $0.small = false } }
        #expect(map.ideas[2].diagram.small)
        for invalid in [0, 15, CGFloat.infinity, CGFloat.nan] {
            #expect(throws: MapError.invalidGraph) {
                try original.edited { $0.map.ideas[0].diagram.importance = invalid }
            }
        }
        #expect(throws: MapError.invalidGraph) { try map.applyDiagram(["b"]) { $0.webOffset.width = .infinity } }
        #expect(map.ideas[2].diagram.webOffset == .zero)
    }

    @Test func canvasResources() throws {
        let file = MapFile()
        let bytes = Data([1, 2, 3])
        let shared = try file.edited { f in
            try f.setDiagramBackdrop(bytes, for: .brainstorm)
            try f.setDiagramBackdrop(bytes, for: .web)
        }
        #expect(shared.resources.count == 1 && shared.referencedKeys == Set(shared.resources.keys))
        #expect(shared.map.diagrams.background(for: .web) == shared.map.diagrams.background(for: .brainstorm))
        let first = try shared.edited { try $0.setDiagramBackdrop(nil, for: .brainstorm) }
        #expect(first.resources == shared.resources)
        let next = try first.edited { try $0.setDiagramBackdrop(nil, for: .web) }
        #expect(next == file)
        #expect(throws: MapError.invalidGraph) {
            try first.edited { try $0.setDiagramBackdrop(bytes, for: .organization) }
        }
        #expect(throws: MapError.invalidFile) {
            try first.edited { try $0.setDiagramBackdrop(Data(), for: .brainstorm) }
        }
        #expect(throws: MapError.missingResource) { try shared.edited { $0.resources.removeAll() } }
        #expect(throws: MapError.invalidGraph) { try shared.edited { $0.map.diagrams.webBackground?.opacity = 5 } }
    }
}
