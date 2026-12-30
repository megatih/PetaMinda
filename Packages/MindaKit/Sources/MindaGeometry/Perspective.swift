import CoreGraphics
import Foundation
import MindaCore
import simd

public struct ProjectedPoint: Sendable {
    public let point: CGPoint
    public let depth: Float
    public let scale: CGFloat
}

public struct SpaceBounds: Sendable {
    public let point: SIMD3<Float>
    public let radius: Float
    public init(_ center: SIMD3<Float>, _ radius: Float) {
        point = center
        self.radius = radius
    }
}

/// Screen points have their origin at the top left. Metal maps positive
/// projected Y upward. Reversed depth keeps precision near the orbit target.
public struct Perspective: Sendable {
    public let orbit: Orbit
    public let size: CGSize
    public let focal: Float
    public let right: SIMD3<Float>
    public let up: SIMD3<Float>
    public let front: SIMD3<Float>
    public let eye: SIMD3<Float>
    public let near: Float
    public let far: Float
    public let matrix: simd_float4x4

    public init(orbit: Orbit, size: CGSize) throws {
        guard orbit.valid, size.isMapSize, size.width > 0, size.height > 0 else { throw MapError.invalidGraph }
        self.orbit = orbit
        self.size = size
        let yaw = orbit.yaw * .pi / 180, elevation = orbit.elevation * .pi / 180
        let f = Float(size.height) * 1.33
        focal = f
        let x = SIMD3<Float>(cos(yaw), 0, -sin(yaw))
        let z = SIMD3<Float>(sin(yaw) * cos(elevation), sin(elevation), cos(yaw) * cos(elevation))
        let y = simd_cross(z, x)
        right = x
        up = y
        front = z
        let e = orbit.target + z * orbit.distance
        eye = e
        near = max(0.2, orbit.distance * 0.00005)
        far = max(2_000_000_000, 4 * orbit.distance)
        let sx = 2 * f / Float(size.width), sy = 2 * f / Float(size.height)
        let depth = near / (far - near)
        let rowX = SIMD4(x, -simd_dot(x, e)) * sx
        let rowY = SIMD4(y, -simd_dot(y, e)) * sy
        let rowZ = SIMD4(z, far - simd_dot(z, e)) * depth
        let rowW = SIMD4(-z, simd_dot(z, e))
        matrix = simd_float4x4(rows: [rowX, rowY, rowZ, rowW])
    }

    public func project(_ world: SIMD3<Float>) -> ProjectedPoint? {
        let delta = world - eye
        let d = -simd_dot(delta, front)
        guard d >= near, d <= far else { return nil }
        let k = focal / d
        let point = CGPoint(
            x: size.width / 2 + CGFloat(simd_dot(delta, right) * k),
            y: size.height / 2 - CGFloat(simd_dot(delta, up) * k))
        return ProjectedPoint(point: point, depth: d, scale: CGFloat(k))
    }

    /// Intersect the ray through a pointer with the horizontal plane of an idea.
    public func floor(_ screen: CGPoint, height: Float) -> SIMD3<Float>? {
        let dx = Float(screen.x - size.width / 2) / focal, dy = Float(size.height / 2 - screen.y) / focal
        let direction = right * dx + up * dy - front
        guard abs(direction.y) > 0.0001 else { return nil }
        let t = (height - eye.y) / direction.y
        guard t >= near, t <= far else { return nil }
        return eye + direction * t
    }

    public func panned(by value: CGSize) -> Orbit {
        var next = orbit
        next.target -= (right * Float(value.width) - up * Float(value.height)) * (orbit.distance / focal)
        return next.valid ? next : orbit
    }
    public func displacement(from start: CGPoint, to end: CGPoint, at height: Float) -> SIMD3<Float>? {
        guard start.isMapPoint, end.isMapPoint else { return nil }
        if let a = floor(start, height: height), let b = floor(end, height: height), abs(front.y) > 0.1 {
            return b - a
        }
        let dx = Float(end.x - start.x), dy = Float(end.y - start.y)
        return (right * dx - up * dy) * (orbit.distance / focal)
    }
    public func fitted(to shapes: [SpaceBounds], padding: CGFloat = 42) -> Orbit {
        guard let first = shapes.first else { return orbit }
        var low = first.point, high = low
        for shape in shapes {
            low = simd_min(low, shape.point - shape.radius)
            high = simd_max(high, shape.point + shape.radius)
        }
        let pad = max(0, min(min(size.width, size.height) * 0.32, padding))
        let h = focal / Float(size.width / 2 - pad), v = focal / Float(size.height / 2 - pad)
        var distance: Float = 30
        var next = orbit
        next.target = (high + low) * 0.5
        for shape in shapes {
            let p = shape.point - next.target
            let x = (abs(simd_dot(p, right)) + shape.radius) * h
            let y = (abs(simd_dot(p, up)) + shape.radius) * v
            distance = max(distance, simd_dot(p, front) + shape.radius + max(x, y))
        }
        next.distance = min(5_000_000_000, distance)
        return next.valid ? next : orbit
    }
}

extension Orbit {
    public func turned(yaw x: Float, elevation y: Float) -> Self {
        guard x.isFinite, y.isFinite else { return self }
        var value = self
        value.yaw = (yaw + x).remainder(dividingBy: 360)
        value.elevation = min(88, max(-88, elevation + y))
        return value
    }
    public func zoomed(by scale: Float) -> Self {
        guard scale.isFinite, scale > 0 else { return self }
        var value = self
        value.distance = max(5, min(5_000_000_000, distance / scale))
        return value
    }
    public func toward(_ other: Self, fraction: Float, bounce: Bool = false) -> Self {
        guard fraction > 0 else { return self }
        if fraction >= 1 { return other }
        let t = fraction * fraction * (3 - 2 * fraction)
        var value = turned(
            yaw: (other.yaw - yaw).remainder(dividingBy: 360) * t, elevation: (other.elevation - elevation) * t)
        value.target = target + (other.target - target) * t
        value.distance = exp(log(distance) * (1 - t) + log(other.distance) * t)
        if bounce { value.distance *= 1 + 0.4 * sin(t * .pi) }
        value.distance = min(5_000_000_000, max(5, value.distance))
        return value
    }
}
