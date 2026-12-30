import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// A bounded, transparent view of an immutable scene. Commands, selection and
/// the grid remain live. No map file contains a page and exports never use one.
public struct CameraPage: Sendable {
    private let revision: UUID
    private let original: Camera
    private let backing: CGFloat
    private let extent: CGRect
    private let image: CGImage

    public init(scene: MapScene, camera: Camera, viewport: CGRect, backing: CGFloat) throws {
        try Task.checkCancellation()
        guard (0.5...4).contains(backing), camera.scale > 0, camera.scale.isFinite,
            camera.offset.x.isFinite, camera.offset.y.isFinite,
            !viewport.isInfinite, !viewport.isEmpty, !viewport.isNull
        else { throw MapError.limitExceeded }

        // Include a margin for short pans, while allocating only the paper
        // that can contain ink. Position its edges on backing pixel boundaries.
        let visible = viewport.insetBy(dx: -viewport.width * 0.16, dy: -viewport.height * 0.16)
        let crop = Self.paintedArea(scene, camera).intersection(visible)
        let pixels = crop.applying(CGAffineTransform(scaleX: backing, y: backing)).integral
        guard !pixels.isNull, (1...16384).contains(pixels.width), (1...16384).contains(pixels.height),
            pixels.width * pixels.height <= 12_000_000,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let cg = CGContext(
                data: nil, width: Int(pixels.width), height: Int(pixels.height),
                bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        cg.translateBy(x: -pixels.minX, y: pixels.maxY)
        let scale = camera.scale * backing
        if scene.alignsToPixels(at: scale) {
            // Sample type, pictures and branch strokes at the actual pixel
            // scale. The editor keeps the original geometry for input.
            cg.scaleBy(x: 1, y: -1)
            let position = CGPoint(x: camera.offset.x * backing, y: camera.offset.y * backing)
            let device = Camera(scale: scale, offset: position)
            let ink = try scene.aligned(to: scale)
            try Task.checkCancellation()
            ink.paint(in: cg, camera: device, cancellable: true, filterReduction: true)
        } else {
            cg.scaleBy(x: backing, y: -backing)
            scene.paint(in: cg, camera: camera, cancellable: true)
        }
        try Task.checkCancellation()
        guard let image = cg.makeImage() else { throw MapError.invalidFile }
        self.image = image
        self.original = camera
        self.revision = scene.revision
        self.backing = backing
        self.extent = pixels.applying(CGAffineTransform(scaleX: 1 / backing, y: 1 / backing))
    }

    private static func paintedArea(_ scene: MapScene, _ camera: Camera) -> CGRect {
        camera.view(scene.bounds.insetBy(dx: -32, dy: -32)).insetBy(dx: -4, dy: -4)
    }

    private func area(for camera: Camera) -> CGRect {
        let ratio = camera.scale / original.scale
        let origin = camera.view(original.world(extent.origin))
        return CGRect(origin: origin, size: CGSize(width: extent.width * ratio, height: extent.height * ratio))
    }

    public func covers(scene: MapScene, camera: Camera, viewport: CGRect, backing: CGFloat) -> Bool {
        guard revision == scene.revision, self.backing == backing,
            (0.65...1.65).contains(camera.scale / original.scale)
        else { return false }
        let needed = Self.paintedArea(scene, camera).intersection(viewport).insetBy(dx: 2, dy: 2)
        return !needed.isEmpty && area(for: camera).insetBy(dx: -0.01, dy: -0.01).contains(needed)
    }

    public func isAligned(_ camera: Camera) -> Bool {
        guard camera.scale == original.scale else { return false }
        let dx = (camera.offset.x - original.offset.x) * backing
        let dy = (camera.offset.y - original.offset.y) * backing
        return abs(dx - dx.rounded()) < 1e-7 && abs(dy - dy.rounded()) < 1e-7
    }

    public func draw(in context: CGContext, camera: Camera) {
        context.saveGState()
        defer { context.restoreGState() }
        context.interpolationQuality = isAligned(camera) ? .none : .medium
        Graphic.picture(image, area(for: camera), 0).draw(in: context)
    }
}
