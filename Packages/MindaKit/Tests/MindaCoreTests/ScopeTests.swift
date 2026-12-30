import MindaCore
import Testing

struct ScopeTests {
    @Test func visibleSelections() throws {
        var map = sampleMap()
        let tree = try map.index()
        let expected: [SelectionScope: [String]] = [
            .all: ["a", "b", "c", "d"], .none: [], .inverse: ["a", "c", "d"], .ancestors: ["a"],
            .descendants: ["c"],
            .parent: ["a"], .children: ["c"], .branch: ["b", "c"], .siblings: ["b", "d"],
            .siblingsAndAncestors: ["a", "b", "d"], .siblingsAndDescendants: ["b", "c", "d"],
            .first: ["b"], .last: ["d"], .previous: [], .next: ["d"], .sameLevel: ["b", "d"],
            .previousLevel: ["a"], .nextLevel: ["c"],
        ]
        for scope in SelectionScope.allCases {
            #expect(tree.select(scope, from: ["b"]) == expected[scope])
        }
        #expect(tree.select(.first, from: []) == [])
        #expect(tree.select(.previous, from: ["d"]) == ["b"])
        #expect(tree.select(.next, from: ["d"]) == [])
        #expect(tree.select(.all, from: []) == tree.visible)
        try map.modify("b") { $0.collapsed = true }
        #expect(try map.index().select(.branch, from: ["b"]) == ["b"])
        #expect(try map.index().select(.inverse, from: ["a", "d"]) == ["b"])
        #expect(try map.index().select(.sameLevel, from: []) == [])
    }

    @Test func persistentVisibility() throws {
        var map = sampleMap()
        try map.fold(to: 1)
        #expect(try map.index().visible == ["a", "b", "d"])
        try map.fold(to: 0)
        #expect(try map.index().visible == ["a"])
        try map.fold(to: nil)
        try map.setHidden(true, ids: ["b"])
        #expect(try map.index().visible == ["a", "d"])
        #expect(throws: MapError.lastRoot) { try map.setHidden(true, ids: ["a"]) }
        #expect(throws: MapError.missingIdea) { try map.setHidden(true, ids: ["bad"]) }
        try map.setHidden(false, ids: ["c"])
        #expect(try map.index().visible == ["a", "b", "c", "d"])
        try map.setHidden(true, ids: ["b", "d"], includingChildren: true)
        try map.setHidden(false, ids: ["b"])
        #expect(try map.index().visible == ["a", "b"])
        try map.showAll()
        #expect(try map.index().visible.count == 4)
    }

    @Test func transientFocus() throws {
        let file = MapFile(map: sampleMap())
        let isolated = try file.focused(on: "c")
        #expect(try isolated.map.index().visible == ["a", "b", "c"])
        #expect(try file.map.index().visible == ["a", "b", "c", "d"])
        #expect(try file.focused(on: nil) == file)
        #expect(throws: MapError.missingIdea) { try file.focused(on: "unknown") }
        let branch = try file.focused(on: "b")
        #expect(try branch.map.index().visible == ["a", "b", "c"])
    }

    @Test func branchPinning() throws {
        var map = sampleMap()
        try map.pin(["c"], in: .ancestry, state: true)
        #expect(map.ideas.filter(\.pinned).map(\.id) == ["a", "b", "c"])
        try map.pin(["b"], in: .subtree, state: false)
        #expect(map.ideas.filter(\.pinned).map(\.id) == ["a"])
        try map.pin(["a"], in: .selection, state: false)
        #expect(map.ideas.allSatisfy { !$0.pinned })
        #expect(throws: MapError.missingIdea) { try map.pin(["absent"], in: .selection, state: true) }
    }
}
