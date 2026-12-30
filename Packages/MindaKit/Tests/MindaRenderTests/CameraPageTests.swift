import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing

@testable import MindaRender

struct CameraPageTests {
    @Test func mutablePathIsolation() {
        let draft = CGMutablePath()
        draft.addRect(CGRect(x: 1, y: 2, width: 3, height: 4))
        let committed = Graphic.shape(draft, CGColor(gray: 0.4, alpha: 1))
        let earlier = committed.bounds
        draft.addRect(CGRect(x: 100, y: 200, width: 800, height: 500))
        #expect(earlier != draft.boundingBoxOfPath)
        #expect(committed.bounds == earlier)
    }

    private func sample() throws -> MapScene {
        var map = MindMap(title: "Walking route", id: "0")
        let idea = try map.add(to: "0", title: "Start")
        try map.modify(idea) { $0.icons = ["tick"] }
        _ = try map.add(to: idea, kind: .box, title: "Turn here")
        map.theme.shadows = true
        return try MapScene(MapFile(map: map))
    }

    private func pixels(_ draw: (CGContext) -> Void) throws -> [UInt8] {
        let context = try #require(
            CGContext(
                data: nil, width: 880, height: 640, bitsPerComponent: 8,
                bytesPerRow: 880 * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.translateBy(x: 0, y: 640)
        context.scaleBy(x: 2, y: -2)
        draw(context)
        let data = try #require(context.data)
        return Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: 880 * 640 * 4))
    }

    @Test func pixelAlignmentAndMovement() throws {
        let scene = try sample()
        let area = CGRect(x: 0, y: 0, width: 440, height: 320)
        var camera = Camera.fitted(to: scene.bounds, size: area.size)
        let page = try CameraPage(scene: scene, camera: camera, viewport: area, backing: 2)
        for _ in 0...1 {
            #expect(page.covers(scene: scene, camera: camera, viewport: area, backing: 2))
            let cached = try pixels { page.draw(in: $0, camera: camera) }
            let drawn = try pixels { scene.draw(in: $0, camera: camera) }
            #expect(drawn.contains { $0 != 0 })
            let errors = zip(cached, drawn).map { abs(Int($0) - Int($1)) }
            #expect(errors.reduce(0, +) < 3000)
            camera.offset.x += 5
            camera.offset.y -= 7
        }
        #expect(!page.covers(scene: try sample(), camera: camera, viewport: area, backing: 2))
        #expect(!page.covers(scene: scene, camera: camera, viewport: area, backing: 1))
        camera.scale *= 1.2
        #expect(page.covers(scene: scene, camera: camera, viewport: area, backing: 2))
        #expect(!page.isAligned(camera))
        camera.scale *= 10
        #expect(!page.covers(scene: scene, camera: camera, viewport: area, backing: 2))
    }

    @Test(arguments: ["5.1.0", "6.0.0"])
    func importedDeviceInk(_ model: String) throws {
        var map = MindMap(title: "Local routes", id: "main")
        map.metadata["model"] = model
        map.theme.shadows = true
        let id = try map.add(to: "main", title: "Rendezvous · 街")
        try map.modify(id) { idea in
            idea.guides = [CGPoint(x: 142.5, y: 60.5)]
            idea.position = CGPoint(x: 320, y: -45)
            idea.style.fontSize = 29.7
        }
        map.ideas[0].imageKey = "media/weather.png"
        let icon = try sample().png(size: CGSize(width: 170, height: 114))
        let file = MapFile(map: map, resources: ["media/weather.png": icon])
        let scene = try MapScene(file, reusing: nil)
        let area = CGRect(x: 0, y: 0, width: 440, height: 320)
        let camera = Camera(scale: 0.31, offset: CGPoint(x: 206.5, y: 159.75))
        let direct = try pixels { scene.draw(in: $0, camera: camera) }
        let projected = try MapScene(file, resolution: 0.62)
        let expected = try pixels { context in
            context.scaleBy(x: 0.5, y: 0.5)
            projected.paint(
                in: context, camera: Camera(scale: 0.62, offset: CGPoint(x: 413, y: 319.5)), cancellable: false,
                filterReduction: true)
        }
        let page = try CameraPage(scene: scene, camera: camera, viewport: area, backing: 2)
        let aligned = try pixels { page.draw(in: $0, camera: camera) }
        let error = zip(aligned, expected).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        #expect(error < 3000)
        #expect(direct != expected)
        #expect(scene.layout.branches[id]?.curve.points.last == map.idea(id)?.position)
        #expect(scene.map == map)
        #expect(scene.unresolvedImages.isEmpty)
    }

    @Test func clipAndLimits() throws {
        let scene = try sample()
        let camera = Camera(scale: 3, offset: CGPoint(x: 60, y: 70))
        let area = CGRect(x: 0, y: 0, width: 95, height: 105)
        let page = try CameraPage(scene: scene, camera: camera, viewport: area, backing: 2)
        #expect(page.isAligned(camera))
        #expect(!page.covers(scene: scene, camera: camera, viewport: area.offsetBy(dx: 200, dy: 0), backing: 2))
        for factor: CGFloat in [0, .nan, .infinity, 1e6] {
            #expect(throws: MapError.self) {
                try CameraPage(scene: scene, camera: camera, viewport: area, backing: factor)
            }
        }
        #expect(throws: MapError.self) {
            try CameraPage(scene: scene, camera: camera, viewport: .zero, backing: 1)
        }
        #expect(throws: MapError.self) {
            try CameraPage(scene: scene, camera: camera, viewport: .infinite, backing: 1)
        }
    }

    @Test func canceledRender() async throws {
        let scene = try sample()
        let render = Task {
            await Task.yield()
            while !Task.isCancelled { await Task.yield() }
            return try CameraPage(
                scene: scene, camera: Camera(),
                viewport: CGRect(x: 0, y: 0, width: 320, height: 240), backing: 1)
        }
        render.cancel()
        await #expect(throws: CancellationError.self) { try await render.value }
    }
}
