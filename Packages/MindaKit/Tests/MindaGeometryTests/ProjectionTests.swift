import CoreGraphics
import MindaCore
import MindaGeometry
import Testing
import simd

struct ProjectionTests {
    @Test func keepSubjectsInFrameAndPickNearest() throws {
        var map = MindMap(title: "Field station", id: "r")
        let place = try map.add(to: "r", title: "Basalt")
        let other = try map.add(to: place, title: "Layers")
        try map.modify(place) {
            $0.position = CGPoint(x: 425, y: -220); $0.spatial.object = .crystal; $0.spatial.scale = 1.3
        }
        try map.modify(other) { $0.position = CGPoint(x: 706, y: -324) }
        try map.connect("r", to: other)
        let space = try SpaceLayout(map)
        #expect(space.nodes.count == 3 && space.rails.count == 3)
        for yaw: Float in [-95, 0, 35, 165] {
            let initial = Orbit().turned(yaw: yaw, elevation: 16)
            let lens = try space.fitted(size: size, from: initial)
            for node in space.nodes {
                let subject = try #require(lens.project(node.center))
                let margin = CGFloat(node.bounds.radius) * subject.scale
                #expect(CGRect(origin: .zero, size: size).insetBy(dx: margin, dy: margin).contains(subject.point))
                #expect(space.hit(subject.point, lens: lens) != nil)
            }
            let target = try space.fitted(size: size, from: initial, on: [other])
            #expect(target.orbit.distance < lens.orbit.distance)
            let mid = lens.orbit.toward(target.orbit, fraction: 0.5, bounce: true)
            #expect(mid.valid && mid.target != target.orbit.target)
            #expect(lens.orbit.toward(target.orbit, fraction: 2) == target.orbit)
        }
        try map.modify(place) { $0.collapsed = true }
        let folded = try SpaceLayout(map)
        #expect(folded.nodes.count == 2 && folded.node(other) == nil && folded.rails.count == 1)
        var orbit = Orbit()
        orbit.elevation = 0
        orbit.yaw = 0
        let front = try Perspective(orbit: orbit, size: size)
        var pair = MindMap(title: "Far", id: "far")
        pair.ideas.append(Idea(id: "near", title: "Near", position: CGPoint(x: 0, y: 250)))
        let overlap = try SpaceLayout(pair)
        let near = try #require(overlap.node("near"))
        let center = try #require(front.project(near.center)).point
        #expect(overlap.hit(center, lens: front) == "near")
        #expect(overlap.hit(center, lens: front, including: ["far"]) == "far")
        #expect(overlap.hit(.zero, lens: front) == nil)
        #expect(front.displacement(from: .zero, to: center, at: 0) != nil && front.orbit.zoomed(by: 0) == orbit)
    }
    let size = CGSize(width: 900, height: 560)
    @Test func viewProjectionAndInversion() throws {
        var orbit = Orbit()
        orbit.target = SIMD3(13, 40, -84)
        let lens = try Perspective(orbit: orbit, size: size)
        let center = try #require(lens.project(orbit.target))
        #expect(center.point.distance(to: CGPoint(x: 450, y: 280)) < 0.01)
        let close = try #require(lens.project(orbit.target + lens.front * 100))
        #expect(close.depth < center.depth && close.scale > center.scale)
        #expect(lens.project(lens.eye + lens.front) == nil)
        #expect(lens.project(lens.eye) == nil)
        #expect(lens.project(lens.eye - lens.front * lens.far * 2) == nil)
        let point = SIMD3<Float>(111, -35, 140)
        let projected = try #require(lens.project(point))
        let actual = try #require(lens.floor(projected.point, height: point.y))
        #expect(simd_distance(actual, point) < 0.001)
        let clip = lens.matrix * SIMD4(point, 1)
        #expect(abs(CGFloat(clip.x / clip.w) * 450 + 450 - projected.point.x) < 0.01)
        #expect(abs(280 - CGFloat(clip.y / clip.w) * 280 - projected.point.y) < 0.01)
        #expect(clip.z > 0 && clip.z < clip.w)
        let delta = CGSize(width: 79, height: 16)
        let pan = try Perspective(orbit: lens.panned(by: delta), size: size)
        let move = try #require(pan.project(orbit.target))
        #expect(move.point.distance(to: center.point.offset(by: delta)) < 0.02)
        let front = try Perspective(orbit: orbit.turned(yaw: 10, elevation: -54), size: size)
        #expect(front.floor(center.point, height: 0) == nil)
        #expect(throws: MapError.invalidGraph) { try Perspective(orbit: orbit, size: .zero) }
    }
}
