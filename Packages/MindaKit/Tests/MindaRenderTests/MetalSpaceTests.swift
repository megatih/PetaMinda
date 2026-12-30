import CoreGraphics
import Foundation
import Metal
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct MetalSpaceTests {
    @Test func depthAndProjection() throws {
        guard MTLCreateSystemDefaultDevice() != nil else { return }
        #expect(try SpatialObject.compass.preview(side: 120).width == 120)
        let size = CGSize(width: 480, height: 320)
        var map = MindMap(title: "Near", id: "b")
        map.ideas[0].position.y = 250
        map.ideas[0].style.ink = "#E34339"
        map.ideas.append(Idea(id: "a", title: "Far"))
        map.ideas[1].style.ink = "#2A47D4"
        let graph = try SpaceLayout(map)
        let model = try SpaceMesh(map, layout: graph)
        let surface = try SpaceRenderer(model)
        var eye = Orbit()
        eye.yaw = 0; eye.elevation = 0; eye.distance = 415
        let lens = try Perspective(orbit: eye, size: size)
        let image = try surface.image(lens: lens, sky: .studio, visibility: [1, 1])
        let far = try surface.image(lens: lens, sky: .studio, visibility: [0, 1])
        let near = try surface.image(lens: lens, sky: .studio, visibility: [1, 0])
        #expect(try MapImage.encode(image) == MapImage.encode(near))
        #expect(try MapImage.encode(image) != MapImage.encode(far))
        var skies = Set<Data>()
        for sky in SkyTheme.allCases {
            skies.insert(try MapImage.encode(surface.image(lens: lens, sky: sky, visibility: [0, 0])))
        }
        #expect(skies.count == 10)
        let highlighted = try surface.image(lens: lens, sky: .studio, visibility: [2, 1])
        #expect(try MapImage.encode(highlighted) != MapImage.encode(near))
        #expect(throws: MapError.invalidGraph) { try surface.image(lens: lens, sky: .studio, visibility: [1]) }
    }
}
