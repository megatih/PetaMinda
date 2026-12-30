import CoreGraphics
import Foundation
import Metal
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct MetalSpaceTests {
    @Test func resolveSmoothEdges() throws {
        guard let device = MTLCreateSystemDefaultDevice() else { return }
        let file = try SpaceDrawingTests().sample(3)
        let space = try SpaceScene(file)
        let surface = try #require(space.surface)
        let size = CGSize(width: 512, height: 320)
        let camera = try Perspective(orbit: Orbit(), size: size)
        let visible = space.project(camera).visibility
        #expect(surface.samples(for: size, smoothing: false) == 1)
        #expect(surface.samples(for: CGSize(width: 8192, height: 8192), smoothing: true) == 1)
        #expect(surface.samples(for: .zero, smoothing: true) == 1)
        guard device.supportsTextureSampleCount(4) else { return }
        #expect(surface.samples(for: size, smoothing: true) == 4)
        let coarse = try surface.image(lens: camera, sky: .studio, visibility: visible, transparent: true)
        let smooth = try surface.image(
            lens: camera, sky: .studio, visibility: visible, transparent: true, smoothing: true)
        #expect(try MapImage.encode(coarse) != MapImage.encode(smooth))
        let data = try #require(smooth.dataProvider?.data)
        let bytes = try #require(CFDataGetBytePtr(data))
        let alpha = stride(from: 3, to: CFDataGetLength(data), by: 4).map { bytes[$0] }
        #expect(alpha.contains(0) && alpha.contains(255))
        #expect(alpha.contains { (32...224).contains($0) })
        let sky = try surface.image(lens: camera, sky: .dawn, visibility: visible, smoothing: true)
        #expect(try MapImage.encode(sky) != MapImage.encode(smooth))
    }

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
