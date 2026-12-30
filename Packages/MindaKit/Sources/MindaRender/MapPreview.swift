import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// Intrinsic preview for documents and galleries. Only the document determines
/// scale and origin. An optional surface changes the output paper, never the fit.
public struct MapPreview {
    public let camera: Camera
    public let size: CGSize
    public let scene: MapScene
    public let unscaledBounds: CGRect

    public init(_ file: MapFile, longestSide: CGFloat = 1000) throws {
        guard (1...16384).contains(longestSide) else { throw MapError.limitExceeded }
        let original = try MapScene(file, resolution: 1)
        func lowerHandle(_ scene: MapScene, scale: CGFloat) -> CGFloat? {
            guard file.map.metadata["model"] != nil else { return nil }
            let bottom = scene.layout.index.visible.compactMap { id -> CGFloat? in
                guard let slot = scene.layout.index.positions[id], file.map.ideas[slot].kind == .branch else {
                    return nil
                }
                return file.map.ideas[slot].position.y
            }.max()
            let clearance: CGFloat = file.map.metadata["model"] == "5.1.0" ? 2 : 8
            return bottom.map { ($0 + 12 - scene.previewBounds.minY) * scale + clearance }
        }
        var bounds = original.previewBounds
        if let handle = lowerHandle(original, scale: 1) {
            bounds.size.height = max(bounds.height, handle)
        }
        let zoom = min(1, longestSide / max(1, bounds.width, bounds.height))
        let resized = zoom == 1 ? original : try MapScene(file, resolution: zoom)
        let measured = resized.previewBounds
        unscaledBounds = bounds
        scene = resized
        camera = Camera(scale: zoom, offset: CGPoint(x: -measured.minX * zoom, y: -measured.minY * zoom))
        let bottom = lowerHandle(resized, scale: zoom)?.rounded() ?? 0
        size = CGSize(width: ceil(measured.width * zoom), height: max(ceil(measured.height * zoom), bottom))
    }

    static func sampleRect(_ rect: CGRect, scale: CGFloat) -> CGRect {
        guard scale > 0, !rect.isEmpty else { return rect }
        func pixel(_ value: CGFloat) -> CGFloat { floor(value * scale + 0.5) / scale }
        let x = pixel(rect.minX), y = pixel(rect.minY)
        return CGRect(
            x: x, y: y, width: max(1 / scale, pixel(rect.maxX) - x), height: max(1 / scale, pixel(rect.maxY) - y))
    }

    public func image() throws -> CGImage {
        try scene.image(size: size, camera: camera)
    }

    public func png(surface: CGSize? = nil) throws -> Data {
        try MapImage.encode(scene.image(size: surface ?? size, camera: camera))
    }
}

/// Individual items have both model-space allowances and minimum screen-space
/// halos. Applying a single fixed inset to the whole drawing loses this distinction.
struct PreviewMeasure {
    private(set) var bounds = CGRect.null
    private(set) var upper: String?
    private(set) var lower: String?
    let scale: CGFloat
    let classic: Bool

    init(model: String?, scale: CGFloat) {
        self.scale = scale
        classic = model == "5.1.0"
    }

    private func stroke(_ width: CGFloat) -> CGFloat {
        let pixels = max(1, (width * scale).rounded())
        return (pixels - max(1, pixels / 2)) / scale
    }

    mutating func include(_ rect: CGRect, id: String? = nil) {
        guard !rect.isNull else { return }
        let padding = (classic ? CGFloat(2) : 8) * max(1, 1 / scale)
        let item = rect.insetBy(dx: -padding, dy: -padding)
        if bounds.isNull || item.minY < bounds.minY { upper = id }
        if bounds.isNull || item.maxY > bounds.maxY { lower = id }
        bounds = bounds.union(item)
    }

    /// Combine extents already measured at the same scale. Keep the original
    /// front-to-back tie breaking used by include(_:id:).
    mutating func include(_ part: PreviewMeasure) {
        guard !part.bounds.isNull else { return }
        if bounds.isNull || part.bounds.minY < bounds.minY { upper = part.upper }
        if bounds.isNull || part.bounds.maxY > bounds.maxY { lower = part.lower }
        bounds = bounds.union(part.bounds)
    }

    mutating func body(_ idea: Idea, box: BoxGeometry) {
        let pad = stroke(idea.style.strokeWidth)
        var rect = box.content.insetBy(dx: -pad, dy: -pad).union(box.envelope)
        if !classic, idea.kind != .central {
            // Non-branch controls need a usable handle even when zoomed out.
            let handle = 10 * max(1, 1 / scale)
            rect = rect.insetBy(dx: -handle, dy: -handle)
        }
        include(rect, id: idea.id)
    }

    mutating func picture(_ art: Picture, in rect: CGRect) {
        let stroke = stroke(art.strokeWidth ?? 1)
        let area = rect.insetBy(dx: -stroke, dy: -stroke)
        guard art.rotation != 0 else { include(area, id: art.id); return }
        let spin = CGAffineTransform(translationX: area.midX, y: area.midY)
            .rotated(by: art.rotation * .pi / 180)
            .translatedBy(x: -area.midX, y: -area.midY)
        let corners = [
            area.origin, CGPoint(x: area.maxX, y: area.minY),
            CGPoint(x: area.maxX, y: area.maxY), CGPoint(x: area.minX, y: area.maxY),
        ]
        var envelope = area
        for (i, point) in corners.enumerated() {
            let p = point.applying(spin)
            let rule: FloatingPointRoundingRule = i == 0 ? .towardZero : .toNearestOrAwayFromZero
            let x = (p.x * scale).rounded(rule) / scale
            let y = (p.y * scale).rounded(rule) / scale
            envelope = envelope.union(CGRect(x: x, y: y, width: 0, height: 0))
        }
        include(envelope, id: art.id)
    }

    mutating func connection(_ line: Curve, guides: [CGPoint], width: CGFloat, arrow: Bool) {
        let marker = (8 * scale).rounded() / scale
        let pad = stroke(width) + marker + (arrow && !classic ? 15 / scale : 0)
        var rect = CGPath.path(guides).boundingBoxOfPath.insetBy(dx: -pad, dy: -pad)
        rect = rect.union(CGPath.path(line.points).boundingBoxOfPath)
        rect = rect.insetBy(dx: -1, dy: -1)
        rect.size.width += 2 / scale
        rect.size.height += 3 / scale
        include(rect)
    }

    mutating func edge(_ branch: Branch, id: String, label: TypeLayout.CurvedLabel?, markers: Bool) {
        let pad = stroke(max(branch.start, branch.end))
        var rect = CGPath.path(branch.curve.points).boundingBoxOfPath.insetBy(dx: -pad, dy: -pad)
        if let label {
            rect = rect.union(label.extent)
            rect = rect.union(CGPath.path(label.baseline.points).boundingBoxOfPath)
            // Empty twigs still reserve a baseline above the stroked tip.
            if label.path.isEmpty, let tip = branch.curve.points.last {
                let height = 8 + max(branch.start, branch.end) * 0.46
                rect = rect.union(CGRect(x: tip.x, y: tip.y - height, width: 0, height: height))
            }
        }
        let buffer: CGFloat = 1 + (markers ? (classic ? 32 : 40) : 0)
        rect = rect.insetBy(dx: -buffer, dy: -buffer)
        rect.size.width += 2 / scale
        rect.size.height += 3 / scale
        include(rect, id: id)
    }
}
