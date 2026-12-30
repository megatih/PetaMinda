import Foundation
import MindaCore
import Testing

struct SpatialModelTests {
    @Test func collectionAndOffsets() throws {
        #expect(SpatialObject.allCases.count == 48 && SkyTheme.allCases.count == 10)
        #expect(Set(SpatialObject.allCases.map(\.title)).count == 48)
        for section in ObjectCategory.allCases {
            #expect(SpatialObject.allCases.filter { $0.category == section }.count == 8)
        }
        var map = MindMap(title: "Night sky", id: "r")
        let key = try map.add(to: "r", title: "Mars")
        let original = try #require(map.idea(key))
        try map.setObject(.planet, on: [key])
        try map.adjustSpatial([key]) { item in
            item.scale = 1.25; item.yaw = 23
        }
        let delta = SIMD3<Float>(15, 35, -30)
        try map.shiftSpatial([key], by: delta)
        let next = try #require(map.idea(key))
        #expect(next.position == original.position && next.spatial.offset == delta)
        #expect(next.spatial.object == .planet && next.spatial.yaw == 23)
        let state = map
        #expect(throws: MapError.invalidGraph) { try map.adjustSpatial([key]) { $0.scale = .infinity } }
        #expect(throws: MapError.invalidGraph) { try map.shiftSpatial([key], by: SIMD3(.nan, 0, 2)) }
        #expect(throws: MapError.missingIdea) { try map.setObject(.tree, on: ["q"]) }
        #expect(map == state)
        try map.resetSpace()
        #expect(map.idea(key) == original)
    }
    @Test func savedCameraAndEnvironment() throws {
        var map = MindMap(id: "r")
        var orbit = Orbit()
        orbit.target = SIMD3<Float>(-30, 80, 70)
        map.space.saved = orbit
        map.space.zoomLocked = true
        map.space.sky = .aurora
        map.space.labels = .main
        map.ideas[0].spatial.object = .compass
        _ = try map.index()
        let copy = try JSONDecoder().decode(MindMap.self, from: JSONEncoder().encode(map))
        #expect(copy == map && copy.space.saved?.target == orbit.target)
        orbit.distance = 0
        map.space.saved = orbit
        #expect(throws: MapError.invalidGraph) { try map.index() }
        map.space.saved = nil
        map.ideas[0].spatial.yaw = 720
        #expect(throws: MapError.invalidGraph) { try map.index() }
    }
}
