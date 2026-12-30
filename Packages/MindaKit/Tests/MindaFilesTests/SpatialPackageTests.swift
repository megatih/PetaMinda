import Foundation
import MindaCore
import MindaFiles
import Testing

struct SpatialPackageTests {
    @Test func backwardReadableCamera() throws {
        let original = MindMap(title: "Orbit", id: "r")
        let text = String(decoding: try JSONEncoder().encode(original), as: UTF8.self)
        #expect(!text.contains("stageSpace") && !text.contains("spatialHint"))
        var file = MapFile(map: original)
        file.map.space.sky = .dawn
        file.map.space.saved = Orbit()
        file.map.ideas[0].spatial.object = .planet
        try file.map.shiftSpatial(["r"], by: SIMD3<Float>(5, 3, -4))
        let encoded = try NativePackage.encode(file)
        #expect(try NativePackage.decode(encoded) == file)
        let restored = try JSONDecoder().decode(MindMap.self, from: Data(text.utf8))
        #expect(restored == original && restored.space == SpatialSettings())
    }
}
