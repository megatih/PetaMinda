import AppKit
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Testing

@testable import PetaMinda

@MainActor struct CanvasPaintTests {
    let viewport = CGRect(x: 0, y: 0, width: 640, height: 480)

    func sample(_ size: Int = 260) throws -> MapScene {
        var map = MindMap(title: "Canopy", id: "0")
        for i in 1..<size {
            let proposal = Idea(
                id: String(i), parent: String((i - 1) / 4), title: "Part \(i)",
                position: CGPoint(x: i % 2 == 0 ? -180 : 180, y: 0))
            map.ideas.append(proposal)
        }
        try map.arrange(measuring: MapScene.measuredLabels(map))
        return try MapScene(MapFile(map: map))
    }

    private func context() throws -> CGContext {
        try #require(
            CGContext(
                data: nil, width: 640, height: 480, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    }

    @Test func smallImportedMap() async throws {
        var map = MindMap(title: "Itinerary")
        map.metadata["model"] = "6.0.0"
        let scene = try MapScene(MapFile(map: map))
        let paint = CanvasPaint()
        let output = try context()
        var camera = Camera(scale: 0.76, offset: CGPoint(x: 325, y: 246))
        var updates = 0
        @MainActor func draw() {
            paint.draw(scene, in: output, camera: camera, viewport: viewport) { updates += 1 }
        }
        draw()
        let pending = try #require(paint.pending)
        await pending.value
        #expect(updates == 1)
        let page = try #require(paint.page)
        camera.offset.x -= 5
        draw()
        #expect(paint.pending == nil && page.isAligned(camera))
        output.scaleBy(x: 2, y: 2)
        draw()
        #expect(paint.page == nil && paint.pending == nil)
        camera.scale = 0.42
        draw()
        let retina = try #require(paint.pending)
        await retina.value
        #expect(updates == 2)
        #expect(paint.page?.covers(scene: scene, camera: camera, viewport: viewport, backing: 2) == true)
        camera.scale = 3
        draw()
        #expect(paint.page == nil && paint.pending == nil)
    }

    @Test func warmAlignAndRefresh() async throws {
        let earlier = try sample()
        let later = try sample()
        var camera = Camera.fitted(to: earlier.bounds, size: viewport.size)
        let paint = CanvasPaint()
        let output = try context()
        var updates = 0
        @MainActor func show(_ scene: MapScene) {
            paint.draw(scene, in: output, camera: camera, viewport: viewport) { updates += 1 }
        }
        show(earlier)
        let abandoned = try #require(paint.pending)
        show(later)
        let task = try #require(paint.pending)
        await abandoned.value
        await task.value
        #expect(abandoned.isCancelled)
        #expect(updates == 1)
        let page = try #require(paint.page)
        #expect(page.covers(scene: later, camera: camera, viewport: viewport, backing: 1))
        #expect(!page.covers(scene: earlier, camera: camera, viewport: viewport, backing: 1))
        show(later)
        #expect(paint.pending == nil)
        camera.zoom(to: camera.scale * 1.14, around: CGPoint(x: 312, y: 212))
        show(later)
        let second = try #require(paint.pending)
        await second.value
        #expect(updates == 2)
        #expect(paint.page?.isAligned(camera) == true)
        paint.cancel()
        #expect(paint.page == nil)
        #expect(paint.pending == nil)
    }

    @Test func releaseDuringPan() async throws {
        let scene = try sample()
        let camera = Camera.fitted(to: scene.bounds, size: viewport.size)
        let output = try context()
        var count = 0
        var paint: CanvasPaint? = CanvasPaint()
        weak let probe = paint
        paint?.draw(scene, in: output, camera: camera, viewport: viewport) { count += 1 }
        let background = try #require(paint?.pending)
        paint = nil
        await background.value
        #expect(probe == nil)
        #expect(count == 0)
    }

    @Test func overviewUsesTheMapAndDisplayOnly() async throws {
        let scene = try sample()
        let next = try sample()
        let size = CGSize(width: 188, height: 126)
        let initial = OverviewRequest(scene, size: size, backing: 2)
        let newMap = OverviewRequest(next, size: size, backing: 2)
        #expect(initial == OverviewRequest(scene, size: size, backing: 2))
        #expect(initial != newMap)
        #expect(initial != OverviewRequest(scene, size: size, backing: 1))
        #expect(initial != OverviewRequest(scene, size: viewport.size, backing: 2))
        #expect(initial.camera == Camera.fitted(to: scene.bounds, size: size, padding: 12, maximumScale: 1))
        let saved = await initial.render(scene)
        let page = try #require(saved?.page)
        #expect(
            page.covers(
                scene: scene, camera: initial.camera, viewport: CGRect(origin: .zero, size: size), backing: 2))
        #expect(saved?.request == initial)
        #expect(await newMap.render(scene) == nil)
        let little = try sample(20)
        #expect(await OverviewRequest(little, size: size, backing: 2).render(little) == nil)
        let invalid = OverviewRequest(scene, size: size, backing: 0)
        let failed = await invalid.render(scene)
        #expect(failed?.request == invalid)
        #expect(failed?.page == nil)
        let job = Task { await initial.render(scene) }
        job.cancel()
        #expect(await job.value == nil)
    }

    @Test func smallDocumentAndActualSize() throws {
        let output = try context()
        let paint = CanvasPaint()
        let little = try sample(35)
        let camera = Camera.fitted(to: little.bounds, size: viewport.size)
        paint.draw(little, in: output, camera: camera, viewport: viewport) {}
        #expect(paint.pending == nil)
        paint.draw(try sample(), in: output, camera: Camera(), viewport: viewport) {}
        #expect(paint.pending == nil)
    }
}
