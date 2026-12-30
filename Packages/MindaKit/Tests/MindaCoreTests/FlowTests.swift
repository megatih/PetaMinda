import CoreGraphics
import Foundation
import Testing
@testable import MindaCore

struct FlowTests {
    @Test func diagramObjects() throws {
        var map = sampleMap()
        #expect(FlowSymbol.allCases.count == 11)
        var ids = [IdeaID]()
        for shape in FlowSymbol.allCases {
            let id = try map.addFlow(shape, at: CGPoint(x: CGFloat(ids.count) * 240, y: 200))
            let item = try #require(map.idea(id))
            #expect(item.kind == .flow && item.parent == nil && item.flowSymbol == shape)
            #expect(!item.title.isEmpty && item.size.height >= 40)
            if let last = ids.last {
                try map.connect(last, to: id)
                #expect(map.connections.last?.paint.route == .orthogonal)
            }
            ids.append(id)
        }
        #expect(try map.index().roots.count == 12)
        let first = try #require(ids.first)
        #expect(throws: MapError.invalidGraph) { try map.reparent(first, to: "a") }
        #expect(throws: MapError.invalidGraph) { try map.insert(.child, at: first) }
        try map.remove([first])
        #expect(map.connections.count == ids.count - 2)
        map.arrangement.automatic = true
        map.arrangement.spacing = 1.5
        let encoded = try JSONEncoder().encode(map)
        #expect(try JSONDecoder().decode(MindMap.self, from: encoded) == map)
        map.arrangement.grid = 0
        #expect(throws: MapError.invalidGraph) { try map.index() }
    }

    @Test func batchMovePreservesGraphDetails() throws {
        var map = sampleMap()
        map.ideas[1].targetPoint = CGPoint(x: 31, y: 22)
        map.ideas[2].sourcePoint = .zero
        map.ideas[2].guides = [.zero]
        var link = Connection(from: "b", to: "c")
        link.points = [.zero]
        map.connections = [link]
        let delta = CGSize(width: -31, height: -22)
        try map.translateSubtrees(["b": delta, "d": CGSize(width: 3, height: 4)])
        #expect(map.ideas[1].targetPoint == .zero)
        #expect(map.ideas[2].sourcePoint == CGPoint(x: -31, y: -22))
        #expect(map.ideas[2].guides == [CGPoint(x: -31, y: -22)])
        #expect(map.connections[0].points == map.ideas[2].guides)
        #expect(throws: MapError.missingIdea) { try map.translateSubtrees(["none": delta]) }
    }
}
