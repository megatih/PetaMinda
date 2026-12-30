import Foundation
import MindaCore

/// A world point, anchor in viewport points, and similarity transform.
/// Using a logarithmic scale keeps apparent zoom speed roughly constant.
public struct SlideViewpoint: Equatable, Sendable {
    public var center: CGPoint
    public var anchor: CGPoint
    public var scale: CGFloat
    public var angle: CGFloat

    public init(bounds: CGRect, size: CGSize, framing: SlideCamera, zoom: Double = 1) throws {
        try framing.validate()
        guard bounds.width > 0, bounds.height > 0, bounds.width.isFinite, bounds.height.isFinite,
            bounds.midX.isFinite, bounds.midY.isFinite, size.isMapSize, size.width > 0, size.height > 0,
            (0.05...16).contains(zoom)
        else { throw PresentationError.invalidFraming }
        center = bounds.center
        angle = framing.rotation * .pi / 180
        let c = abs(cos(angle)), s = abs(sin(angle))
        let width = bounds.width * c + bounds.height * s
        let height = bounds.width * s + bounds.height * c
        let pad = min(size.width, size.height) * 0.11
        scale =
            min(
                (size.width - pad * 2) / width, (size.height - pad * 2) / height, min(size.width, size.height) / 80
            ) * zoom * framing.zoom
        anchor = CGPoint(
            x: size.width * (0.5 + framing.offset.width), y: size.height * (0.5 + framing.offset.height))
    }
    public var transform: CGAffineTransform {
        CGAffineTransform(translationX: anchor.x, y: anchor.y).rotated(by: angle)
            .scaledBy(x: scale, y: scale).translatedBy(x: -center.x, y: -center.y)
    }
    public func toward(_ other: Self, fraction: CGFloat, bounce: Bool) -> Self {
        guard fraction.isFinite, fraction > 0 else { return self }
        if fraction >= 1 { return other }
        let t = fraction * fraction * (3 - 2 * fraction)
        var next = self
        next.center = center.interpolate(to: other.center, fraction: t)
        next.anchor = anchor.interpolate(to: other.anchor, fraction: t)
        next.scale = exp(log(scale) * (1 - t) + log(other.scale) * t)
        if bounce { next.scale *= 1 - 0.42 * sin(.pi * t) }
        next.angle = angle + atan2(sin(other.angle - angle), cos(other.angle - angle)) * t
        return next
    }
}
