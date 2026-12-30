import CoreGraphics
import Foundation
import MindaCore
import Testing

struct FragmentTests {
    func media() -> MapFile {
        var map = sampleMap()
        map.metadata["private"] = "retained data"
        map.containerIDs = ["raw"]
        map.ideas[2].imageKey = "data/icon"
        map.ideas[2].guides = [.zero]
        map.pictures = [
            Picture(owner: "b", key: "data/picture", frame: .zero),
            Picture(owner: "a", key: "private", frame: .zero),
        ]
        map.pictures[0].workbook = "data/table"
        map.connections = [Connection(from: "b", to: "c"), Connection(from: "a", to: "b")]
        return MapFile(
            map: map,
            resources: [
                "data.xml": Data([10]), "private": Data([20]), "data/icon": Data([1]), "data/picture": Data([2]),
                "data/table": Data([3]),
            ])
    }

    @Test func cleanFragment() throws {
        let file = media()
        let piece = try MapFragment(file, ids: ["b", "c"])
        let encoded = try piece.encoded()
        let decoded = try MapFragment.decode(encoded)
        #expect(decoded == piece)
        #expect(!String(decoding: encoded, as: UTF8.self).contains(file.map.id.uuidString))
        #expect(decoded.outline == "β\n\t東京")
        #expect(decoded.map.metadata.isEmpty)
        #expect(decoded.map.containerIDs.isEmpty)
        #expect(decoded.map.ideas.map(\.id) == ["b", "c"])
        #expect(decoded.map.connections.count == 1 && decoded.map.pictures.count == 1)
        #expect(Set(decoded.resources.keys) == ["data/icon", "data/picture", "data/table"])
        #expect(try MapFragment(file, ids: ["b"], subtrees: false).outline == "β")
        #expect(throws: MapError.missingIdea) { try MapFragment(file, ids: []) }
        #expect(throws: MapError.missingIdea) { try MapFragment(file, ids: ["blank"]) }
        #expect(throws: MapError.invalidFile) { try MapFragment.decode(Data()) }
        #expect(throws: MapError.invalidFile) { try MapFragment.decode(Data("broken".utf8)) }
        var damaged = file
        damaged.resources["data/icon"] = nil
        #expect(throws: MapError.missingResource) { try MapFragment(damaged, ids: ["b"]) }
    }

    @Test func pasteWithConflictingNames() throws {
        let file = media()
        let piece = try MapFragment(file, ids: ["b"])
        var target = MapFile(map: MindMap(title: "Research", id: "b"), resources: ["data/icon": Data([4])])
        let pasted = try target.paste(piece, into: "b", at: CGPoint(x: 320, y: 100))
        let root = try #require(pasted.first)
        let leaf = try #require(target.map.index().children[root]?.first)
        #expect(root != "b" && leaf != "c")
        #expect(target.map.idea(root)?.parent == "b")
        #expect(target.map.idea(root)?.position == CGPoint(x: 320, y: 100))
        #expect(target.map.idea(leaf)?.guides == [CGPoint(x: 75, y: 50)])
        #expect(target.map.connections[0].from == root && target.map.connections[0].to == leaf)
        #expect(target.map.pictures[0].owner == root)
        #expect(target.resources["data/icon"] == Data([4]))
        let key = try #require(target.map.idea(leaf)?.imageKey)
        #expect(target.resources[key] == Data([1]))
        #expect(target.resources["data/picture"] == Data([2]))
        try target.validate()
        let previous = target
        #expect(throws: MapError.missingIdea) { try target.paste(piece, into: "bogus") }
        #expect(target == previous)
        let copies = try target.paste(piece, into: nil)
        #expect(copies != pasted)
        #expect(target.map.idea(copies[0])?.kind == .central)
        #expect(target.map.pictures.count == 2)
        try target.validate()
    }

    @Test func textOutline() throws {
        let text = "  Sun\n    Light\n      Moon\n  River\r\n\t\tWater\n\n"
        let part = try MapFragment(outline: text)
        #expect(part.outline == "Sun\n\tLight\n\t\tMoon\nRiver\n\tWater")
        #expect(try part.map.index().roots.count == 2)
        var target = MapFile(map: sampleMap())
        try target.map.modify("c") { $0.collapsed = true }
        let pasted = try target.paste(part, into: "c")
        #expect(try target.map.index().children["c"] == pasted)
        #expect(target.map.idea("c")?.collapsed == false)
        #expect(throws: MapError.invalidFile) { try MapFragment(outline: "   \n \t") }
        #expect(throws: MapError.limitExceeded) {
            try MapFragment(outline: String(repeating: "Word\n", count: 20_001))
        }
    }

    @Test func disconnectedSelection() throws {
        var file = MapFile(map: sampleMap())
        let part = try MapFragment(file, ids: ["a", "b", "d"], subtrees: false)
        #expect(part.outline == "Research\n\tβ\n\tδ")
        let roots = try file.paste(part, into: "a")
        #expect(file.map.idea(roots[0])?.kind == .box)
        let leaves = try MapFragment(file, ids: ["d", "c"], subtrees: false)
        #expect(try leaves.map.index().roots.count == 2)
        try file.validate()
    }
}
