import CoreGraphics
import MindaCore
import MindaGeometry
import Testing
import simd
@testable import MindaRender

struct SpatialMeshTests {
    @Test func objectSurfaces() throws {
        var shapes = Set<[UInt32]>()
        for item in SpatialObject.allCases {
            let solid = SolidBuilder()
            solid.illustrate(item)
            let mesh = solid.mesh
            #expect(mesh.vertices.count >= 24 && mesh.indices.count % 3 == 0)
            #expect(mesh.indices.allSatisfy { Int($0) < mesh.vertices.count })
            #expect(
                mesh.vertices.allSatisfy { value in
                    let normal = SIMD3(value.normal.x, value.normal.y, value.normal.z)
                    return abs(simd_length(normal) - 1) < 0.001 && simd_length(value.position) < 1.75
                })
            let signature = mesh.vertices.flatMap {
                [$0.position.x.bitPattern, $0.position.y.bitPattern, $0.position.z.bitPattern]
            }
            #expect(shapes.insert(signature).inserted)
        }
        #expect(shapes.count == 48)
    }
    @Test func meshOwnershipAndLimits() throws {
        var map = MindMap(id: "a")
        _ = try map.add(to: "a", title: "Notes")
        map.ideas[1].position = CGPoint(x: 320, y: -70)
        map.ideas[1].spatial.object = .tree
        let mesh = try SpaceMesh(map, layout: SpaceLayout(map))
        #expect(mesh.vertices.contains { $0.position.w == 1 })
        #expect(mesh.vertices.contains { $0.position.w == 0 })
        #expect(mesh.indices.count > 1800)
        map.space.showObjects = false
        let simple = try SpaceMesh(map, layout: SpaceLayout(map))
        #expect(simple.vertices.count < mesh.vertices.count)
        #expect(MemoryLayout<SolidVertex>.stride == 48)
    }
}
