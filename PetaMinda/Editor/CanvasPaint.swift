import AppKit
import MindaCore
import Foundation
import MindaGeometry
import MindaRender

/// Reuse detailed pixels for a moving camera, independently of the live overlays.
/// Hold at most one completed page and one render task per canvas.
@MainActor
final class CanvasPaint {
    private struct Request: Equatable {
        let revision: UUID
        let camera: Camera
        let viewport: CGRect
        let backing: CGFloat
    }

    private(set) var pending: Task<Void, Never>?
    private(set) var page: CameraPage?
    private var request: Request?
    private var failed: Request?
    private var refining = false

    isolated deinit { pending?.cancel() }

    func cancel() {
        stop()
        page = nil
        failed = nil
    }

    private func stop() {
        pending?.cancel()
        pending = nil
        request = nil
    }

    func draw(
        _ scene: MapScene, in cg: CGContext, camera: Camera, viewport: CGRect,
        refresh: @escaping @MainActor () -> Void
    ) {
        let scale = hypot(cg.ctm.a, cg.ctm.b)
        let next = Request(revision: scene.revision, camera: camera, viewport: viewport, backing: scale)
        let visible = camera.view(scene.bounds).intersection(viewport)
        let dense = scene.layout.index.visible.count >= 160 && camera.scale < 0.55
        guard dense || scene.alignsToPixels(at: camera.scale * scale),
            !visible.isNull, visible.width > 2, visible.height > 2, failed != next
        else {
            if pending != nil || page != nil { cancel() }
            scene.draw(in: cg, camera: camera)
            return
        }
        let finished: Bool
        if let page, page.covers(scene: scene, camera: camera, viewport: viewport, backing: scale) {
            page.draw(in: cg, camera: camera)
            if page.isAligned(camera) {
                if pending != nil { stop() }
                return
            }
            finished = true
        } else {
            page = nil
            if dense {
                scene.drawWhilePreparing(in: cg, camera: camera)
            } else {
                scene.draw(in: cg, camera: camera)
            }
            finished = false
        }

        if let request, request.revision == scene.revision, request.backing == scale {
            // Allow the first page to finish even if the camera is moving.
            // During a gesture postpone subpixel refinement until the last change.
            if !refining || request == next { return }
        }
        stop()
        request = next
        refining = finished
        pending = Task { [weak self] in
            let rendered: CameraPage?
            do {
                if finished { try await Task.sleep(for: .milliseconds(90)) }
                rendered = try await Self.build(scene, next)
            } catch { rendered = nil }
            guard !Task.isCancelled, let self, request == next else { return }
            request = nil
            pending = nil
            page = rendered
            failed = rendered == nil ? next : nil
            refresh()
        }
    }

    @concurrent private static func build(_ scene: MapScene, _ request: Request) async throws -> CameraPage {
        try CameraPage(scene: scene, camera: request.camera, viewport: request.viewport, backing: request.backing)
    }
}
