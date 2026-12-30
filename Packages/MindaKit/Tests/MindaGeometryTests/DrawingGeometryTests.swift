import CoreGraphics
import MindaCore
import Testing
@testable import MindaGeometry

struct DrawingGeometryTests {
    @Test func traceKeepsCornersAndEnds() throws {
        let flat = (0...100).map { CGPoint(x: $0, y: 0) }
        #expect(Trace.guides(in: flat, tolerance: 1).isEmpty)
        let first = CGPoint(x: 100, y: 0)
        let arc = flat + (0...90).map { CGPoint(x: 100, y: $0) }
        #expect(Trace.guides(in: arc, tolerance: 1) == [first])
        let wave = (0...500).map { CGPoint(x: CGFloat($0) * 5, y: $0.isMultiple(of: 2) ? 15 : 0) }
        let limited = Trace.guides(in: wave, tolerance: 0.1)
        #expect(limited.count <= 128 && limited.count > 10)
        #expect(!limited.contains(wave[0]) && !limited.contains(wave[500]))
        #expect(Trace.guides(in: [], tolerance: 1).isEmpty)
        #expect(Trace.guides(in: [.zero, .zero, .zero], tolerance: 1).isEmpty)
    }

    @Test func handlesResolveRelativeGuides() throws {
        var map = MindMap(title: "Task", id: "root")
        let id = try map.add(to: "root", at: CGPoint(x: 300, y: 0))
        try map.modify(id) {
            $0.guides = [CGPoint(x: 0.5, y: 55)]
            $0.attributes["relativeControls"] = "true"
        }
        let layout = try BranchLayout(map)
        let node = try #require(map.idea(id))
        #expect(layout.handles(for: node) == [CGPoint(x: 150, y: 55)])
        let root = try #require(map.idea("root"))
        #expect(layout.handles(for: root).isEmpty)
        try map.setGuides([], on: id)
        let auto = try #require(map.idea(id))
        #expect(try BranchLayout(map).handles(for: auto).count == 1)
        try map.setGuides([CGPoint(x: 100, y: 0), CGPoint(x: 200, y: 0)], on: id)
        #expect(try BranchLayout(map).handles(for: map.idea(id)!) == map.idea(id)?.guides)
    }

    @Test func endpointsAndRoutes() throws {
        let a = Idea(id: "a", kind: .box, title: "Start")
        let b = Idea(id: "b", kind: .box, title: "End", position: CGPoint(x: 300, y: 0))
        var link = Connection(from: "a", to: "b")
        link.appearance = LinkAppearance()
        link.appearance?.route = .straight
        let straight = RelationshipPath(link, source: a, target: b, center: .zero)
        #expect(straight.anchors == [CGPoint(x: 75, y: 0), CGPoint(x: 225, y: 0)])
        link.appearance?.route = .orthogonal
        var lower = b
        lower.position.y = 200
        let rightAngle = RelationshipPath(link, source: a, target: lower, center: .zero)
        #expect(rightAngle.anchors.count >= 4)
        for (p, q) in zip(rightAngle.anchors, rightAngle.anchors.dropFirst()) {
            #expect(p.x == q.x || p.y == q.y)
        }
        link.appearance = nil
        let legacy = RelationshipPath(link, source: a, target: lower, center: .zero)
        #expect(legacy.anchors == [a.position, lower.position])
        link.appearance = LinkAppearance()
        link.points = [CGPoint(x: 140, y: -100)]
        let custom = RelationshipPath(link, source: a, target: lower, center: .zero)
        #expect(custom.anchors.contains(link.points[0]))
        #expect(custom.anchors.first != a.position)
        #expect(custom.curve.length > straight.curve.length)
    }

    @Test func convexEnvelope() {
        let a = CGPoint(x: 0, y: 0), b = CGPoint(x: 100, y: 0), c = CGPoint(x: 50, y: 80)
        let hull = Enclosure.hull([b, c, c, a, CGPoint(x: 44, y: 45)])
        #expect(hull.count == 3)
        #expect(hull.contains(a) && hull.contains(b) && hull.contains(c))
        #expect(Enclosure.hull([a, b]).count == 2)
        #expect(Enclosure.hull([]).isEmpty)
    }
}
