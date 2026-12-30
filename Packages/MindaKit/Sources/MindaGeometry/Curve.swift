import CoreGraphics
import Foundation

public struct CurveSample: Sendable {
    public let position: CGPoint
    public let tangent: CGPoint
    public var angle: CGFloat { atan2(tangent.y, tangent.x) }

    /// Positive offsets point to the reader's upper side on a left-to-right path.
    public func offset(_ amount: CGFloat) -> CGPoint {
        CGPoint(x: position.x + tangent.y * amount, y: position.y - tangent.x * amount)
    }
}

/// An arc-length table for drawing strokes, shaping curved labels and picking a path.
public struct Curve: Sendable {
    public let points: [CGPoint]
    public let length: CGFloat
    private let distances: [CGFloat]

    public init(points anchors: [CGPoint], smooth: Bool = true) {
        var unique = [anchors.first ?? .zero]
        for point in anchors.dropFirst() where point.distance(to: unique[unique.count - 1]) > 0.0001 {
            unique.append(point)
        }
        if let end = anchors.last, unique.count > 1 { unique[unique.count - 1] = end }
        points = smooth && unique.count > 2 ? Self.spline(unique) : unique
        var cumulative: [CGFloat] = [0]
        var length: CGFloat = 0
        for i in points.indices.dropFirst() {
            length += points[i - 1].distance(to: points[i])
            cumulative.append(length)
        }
        distances = cumulative
        self.length = length
    }

    public func at(_ fraction: CGFloat) -> CurveSample {
        guard length > 0 else { return CurveSample(position: points[0], tangent: CGPoint(x: 1, y: 0)) }
        let goal = min(1, max(0, fraction)) * length
        var lo = 0, hi = points.count - 1
        while lo + 1 < hi {
            let mid = (lo + hi) / 2
            if distances[mid] < goal { lo = mid } else { hi = mid }
        }
        let local = (goal - distances[lo]) / max(0.000001, distances[hi] - distances[lo])
        let p = points[lo].interpolate(to: points[hi], fraction: local)
        return CurveSample(position: p, tangent: points[lo].direction(to: points[hi]))
    }

    public func distance(to point: CGPoint) -> CGFloat {
        var best = points[0].distance(to: point)
        for i in points.indices.dropFirst() {
            let a = points[i - 1], b = points[i]
            let dx = b.x - a.x, dy = b.y - a.y
            let projection = ((point.x - a.x) * dx + (point.y - a.y) * dy) / max(0.0000001, dx * dx + dy * dy)
            let foot = a.interpolate(to: b, fraction: min(1, max(0, projection)))
            best = min(best, point.distance(to: foot))
        }
        return best
    }

    public func outline(start: CGFloat, end: CGFloat) -> [CGPoint] {
        var left: [CGPoint] = []
        var right: [CGPoint] = []
        for i in points.indices {
            let normal = points[max(0, i - 1)].direction(to: points[min(i + 1, points.count - 1)])
            let sample = CurveSample(position: points[i], tangent: normal)
            let half = (start + (end - start) * distances[i] / max(length, 0.001)) / 2
            left.append(sample.offset(half))
            right.append(sample.offset(-half))
        }
        return left + right.reversed()
    }

    /// Natural cubic interpolation, parameterized by chord length. Solve the tridiagonal
    /// system for both coordinates together, then sample each span with bounded work.
    private static func spline(_ p: [CGPoint]) -> [CGPoint] {
        let n = p.count
        let h = (1..<n).map { p[$0 - 1].distance(to: p[$0]) }
        var upper = [CGFloat](repeating: 0, count: n)
        var second = [CGPoint](repeating: .zero, count: n)
        for i in 1..<(n - 1) {
            let a = h[i - 1], b = h[i]
            let d = 2 * (a + b) - a * upper[i - 1]
            upper[i] = b / d
            let slope0 = p[i - 1].direction(to: p[i])
            let slope1 = p[i].direction(to: p[i + 1])
            second[i] = CGPoint(
                x: (6 * (slope1.x - slope0.x) - a * second[i - 1].x) / d,
                y: (6 * (slope1.y - slope0.y) - a * second[i - 1].y) / d)
        }
        for i in (1..<(n - 1)).reversed() {
            second[i].x -= upper[i] * second[i + 1].x
            second[i].y -= upper[i] * second[i + 1].y
        }
        var result = [p[0]]
        let budget = max(2, 2048 / n)
        for i in 0..<(n - 1) {
            let count = min(budget, max(4, Int(min(128, ceil(h[i] / 5)))))
            let factor = h[i] * h[i] / 6
            for k in 1..<count {
                let t = CGFloat(k) / CGFloat(count)
                let a = 1 - t
                let s = factor * (a * a * a - a), u = factor * (t * t * t - t)
                let linear = p[i].interpolate(to: p[i + 1], fraction: t)
                let x = linear.x + s * second[i].x + u * second[i + 1].x
                let y = linear.y + s * second[i].y + u * second[i + 1].y
                result.append(CGPoint(x: x, y: y))
            }
            result.append(p[i + 1])
        }
        return result
    }
}

extension CGPoint {
    public func interpolate(to other: CGPoint, fraction: CGFloat) -> CGPoint {
        CGPoint(x: x + (other.x - x) * fraction, y: y + (other.y - y) * fraction)
    }
    public func distance(to point: CGPoint) -> CGFloat { hypot(point.x - x, point.y - y) }
    public func direction(to point: CGPoint) -> CGPoint {
        let length = max(0.000001, distance(to: point))
        return CGPoint(x: (point.x - x) / length, y: (point.y - y) / length)
    }
}

extension CGRect {
    public var center: CGPoint { CGPoint(x: midX, y: midY) }
    public init(center: CGPoint, size: CGSize) {
        self.init(
            x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
    }
}
