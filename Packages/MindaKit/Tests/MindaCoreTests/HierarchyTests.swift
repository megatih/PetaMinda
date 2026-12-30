import CoreGraphics
import MindaCore
import Testing

struct HierarchyTests {
    @Test func insertInterveningSteps() throws {
        var map = MindMap(title: "City", id: "r")
        let coast = try map.add(to: "r", title: "Coast")
        let port = try map.add(to: coast, title: "Port")
        let sand = try map.add(to: coast, title: "Sand")
        let next = try map.insert(.following, at: coast, title: "Park")
        let first = try map.insert(.preceding, at: coast, kind: .box, title: "Rail")
        #expect(try map.index().children["r"] == [first, coast, next])
        #expect(map.idea(first)?.kind == .box)
        let originalEdge = map.idea(coast)?.incomingID
        let north = try map.insert(.above, at: coast, title: "North")
        #expect(try map.index().children["r"] == [first, north, next])
        #expect(map.idea(coast)?.parent == north)
        #expect(map.idea(north)?.style.ink == map.idea(coast)?.style.ink)
        #expect(map.idea(coast)?.incomingID == originalEdge)
        #expect(map.idea(coast)?.position != map.idea(north)?.position)
        try map.modify(coast) { $0.collapsed = true }
        let access = try map.insert(.below, at: coast, kind: .box, title: "Access")
        let index = try map.index()
        #expect(index.children[coast] == [access])
        #expect(index.children[access] == [port, sand])
        #expect(index.visible.contains(port))
        #expect(index.traversal == index.visible)
        #expect(index.ancestors(of: [port, sand]) == [access, coast, north, "r"])
        #expect(index.topmost(in: [port, next, coast, sand]) == [coast, next])
        let leaf = try map.insert(.child, at: port, title: "Pier")
        #expect(map.idea(leaf)?.parent == port)
        let fallback = try map.insert(.following, at: "r")
        #expect(map.idea(fallback)?.parent == "r")
        #expect(throws: MapError.invalidGraph) { try map.insert(.above, at: "r") }
        #expect(throws: MapError.missingIdea) { try map.insert(.above, at: "missing") }
    }

    @Test func reparentAndConvert() throws {
        var map = MindMap(title: "Seeds", id: "r")
        let a = try map.add(to: "r", title: "Orange")
        let a1 = try map.add(to: a, title: "Seedling")
        let b = try map.add(to: "r", title: "Pine")
        let before = map
        #expect(throws: MapError.invalidGraph) { try map.reparent(a, to: a1) }
        #expect(throws: MapError.invalidGraph) { try map.reparent("r", to: "r") }
        #expect(throws: MapError.missingIdea) { try map.reparent(a, to: "missing") }
        #expect(throws: MapError.missingIdea) { try map.reparent("?", to: a) }
        #expect(throws: MapError.invalidGraph) { try map.convert("r", to: .branch) }
        #expect(map == before)
        try map.modify(b) { $0.collapsed = true }
        let edge = map.idea(a)?.incomingID
        try map.reparent(a, to: b)
        #expect(map.idea(a)?.incomingID == edge)
        #expect(try map.index().visible == ["r", b, a, a1])
        try map.convert(a, to: .box)
        #expect(map.idea(a)!.size.width > 50)
        try map.convert(a, to: .branch)
        #expect(map.idea(a)!.size == .zero)
        try map.reparent(a, to: nil)
        #expect(map.idea(a)?.kind == .central)
        #expect(map.idea(a)?.incomingID == nil)
        #expect(try map.index().children[a] == [a1])
        let label = try map.addRoot(kind: .floating, title: "Season", at: CGPoint(x: 135, y: -60))
        try map.reparent(label, to: b)
        #expect(map.idea(label)?.kind == .box)
        try map.modify(label) { $0.imageKey = "art" }
        #expect(throws: MapError.invalidGraph) { try map.convert(label, to: .branch) }
        #expect(throws: MapError.invalidGraph) { try map.addRoot(kind: .branch, title: "No", at: .zero) }
        try map.reparent(a, to: "r", at: 0)
        #expect(try map.index().children["r"] == [a, b])
        let restored = map
        try map.reparent(a, to: "r")
        #expect(map == restored)
    }

    @Test func swappingAndReordering() throws {
        var map = MindMap(title: "Trail", id: "r")
        let a = try map.add(to: "r", at: CGPoint(x: -200, y: 0))
        let child = try map.add(to: a)
        let b = try map.add(to: "r", at: CGPoint(x: 250, y: 50))
        let c = try map.add(to: "r", at: CGPoint(x: 240, y: -100))
        var link = Connection(from: a, to: child)
        link.points = [.zero]
        map.connections.append(link)
        let original = try #require(map.idea(child)?.position)
        try map.swapLocations(a, b)
        #expect(map.idea(b)?.position == CGPoint(x: -200, y: 0))
        #expect(map.idea(child)?.position == original.offset(by: CGSize(width: 450, height: 50)))
        #expect(map.connections[0].points == [CGPoint(x: 450, y: 50)])
        #expect(try map.index().children["r"] == [b, a, c])
        try map.reorder(c, to: -1)
        try map.reorder(b, to: 500)
        #expect(try map.index().children["r"] == [c, a, b])
        try map.modify(a) { $0.pinned = true }
        let saved = map
        #expect(throws: MapError.invalidGraph) { try map.swapLocations(a, c) }
        #expect(throws: MapError.invalidGraph) { try map.swapLocations(child, "r") }
        #expect(throws: MapError.invalidGraph) { try map.swapLocations(b, b) }
        #expect(throws: MapError.missingIdea) { try map.swapLocations("unknown", c) }
        #expect(throws: MapError.missingIdea) { try map.reorder("unknown", to: 1) }
        #expect(saved == map)
    }

    @Test func adoptNestedChildrenInOrder() throws {
        var map = MindMap(title: "Plan", id: "r")
        let a = try map.add(to: "r")
        let b = try map.add(to: "r")
        let c = try map.add(to: "r")
        let x = try map.add(to: b)
        let y = try map.add(to: b)
        let z = try map.add(to: x)
        map.connections = [Connection(from: a, to: z), Connection(from: b, to: x)]
        map.pictures = [Picture(owner: x, key: "x", frame: .zero), Picture(owner: z, key: "z", frame: .zero)]
        #expect(throws: MapError.lastRoot) { try map.removePreservingChildren(["r"]) }
        #expect(throws: MapError.missingIdea) { try map.removePreservingChildren(["?"]) }
        try map.removePreservingChildren([b, x])
        #expect(try map.index().children["r"] == [a, z, y, c])
        #expect(map.connections.map(\.to) == [z])
        #expect(map.pictures.map(\.owner) == [z])
        #expect(map.idea(z)?.parent == "r")
    }
}
