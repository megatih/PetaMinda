import CoreGraphics

/// A uniform document-to-view transform. Coordinates increase downward in both spaces.
public struct Camera: Sendable, Equatable {
    public var scale: CGFloat
    public var offset: CGPoint

    public init(scale: CGFloat = 1, offset: CGPoint = .zero) {
        self.scale = scale
        self.offset = offset
    }

    public static func fitted(
        to rect: CGRect, size: CGSize, padding: CGFloat = 44,
        maximumScale: CGFloat = 1.5
    ) -> Camera {
        guard !rect.isNull, !rect.isEmpty, size.width > 0, size.height > 0 else { return Camera() }
        let sx = max(1, size.width - 2 * padding) / rect.width
        let sy = max(1, size.height - 2 * padding) / rect.height
        let factor = min(maximumScale, sx, sy)
        return Camera(
            scale: factor,
            offset: CGPoint(
                x: size.width / 2 - factor * rect.midX,
                y: size.height / 2 - factor * rect.midY))
    }

    public func world(_ point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - offset.x) / scale, y: (point.y - offset.y) / scale)
    }

    public func view(_ point: CGPoint) -> CGPoint {
        CGPoint(x: offset.x + point.x * scale, y: offset.y + point.y * scale)
    }

    public func view(_ rect: CGRect) -> CGRect {
        CGRect(origin: view(rect.origin), size: CGSize(width: rect.width * scale, height: rect.height * scale))
    }

    public mutating func zoom(to newScale: CGFloat, around point: CGPoint) {
        let fixed = world(point)
        scale = max(0.01, min(16, newScale))
        offset = CGPoint(x: point.x - scale * fixed.x, y: point.y - scale * fixed.y)
    }
}
