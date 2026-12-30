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
public struct Curve: Equatable, Sendable {
    public let points: [CGPoint]
    public let length: CGFloat
    private let distances: [CGFloat]
    private let guideDistances: [CGFloat]

    public init(points anchors: [CGPoint], smooth: Bool = true, pixelScale: CGFloat? = nil) {
        var unique = [anchors.first ?? .zero]
        for point in anchors.dropFirst() where point.distance(to: unique[unique.count - 1]) > 0.0001 {
            unique.append(point)
        }
        if let end = anchors.last, unique.count > 1 { unique[unique.count - 1] = end }
        var guides = [CGFloat]()
        points =
            smooth && unique.count > 2
            ? Self.spline(unique, guideDistances: &guides, pixelScale: pixelScale) : unique
        var cumulative: [CGFloat] = [0]
        var length: CGFloat = 0
        for i in points.indices.dropFirst() {
            length += points[i - 1].distance(to: points[i])
            cumulative.append(length)
        }
        distances = cumulative
        guideDistances = guides.isEmpty ? cumulative : guides
        self.length = length
    }

    public func at(_ fraction: CGFloat) -> CurveSample {
        sample(fraction, table: distances)
    }

    /// A file may pin artwork to a fraction of the control polygon. This puts
    /// a pin at a guide exactly even when the intervening curve bulges.
    public func onChord(_ fraction: CGFloat) -> CurveSample {
        sample(fraction, table: guideDistances)
    }

    private func sample(_ fraction: CGFloat, table: [CGFloat]) -> CurveSample {
        guard let total = table.last, total > 0 else {
            return CurveSample(position: points[0], tangent: CGPoint(x: 1, y: 0))
        }
        let goal = min(1, max(0, fraction)) * total
        var lo = 0, hi = points.count - 1
        while lo + 1 < hi {
            let mid = (lo + hi) / 2
            if table[mid] < goal { lo = mid } else { hi = mid }
        }
        let local = (goal - table[lo]) / max(0.000001, table[hi] - table[lo])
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
    private static func spline(_ p: [CGPoint], guideDistances: inout [CGFloat], pixelScale: CGFloat?) -> [CGPoint]
    {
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
        if let zoom = pixelScale, zoom.isFinite, zoom > 0 {
            var knots: [CGFloat] = [0]
            for delta in h { knots.append(knots[knots.count - 1] + delta) }
            let extent = knots[n - 1]
            if extent * zoom < 1 {
                guideDistances = knots
                return p
            }
            func evaluate(_ arc: CGFloat) -> CGPoint {
                var i = 0, right = n - 1
                while i + 1 < right {
                    let probe = (i + right) / 2
                    if knots[probe] < arc { i = probe } else { right = probe }
                }
                let t = (arc - knots[i]) / h[i]
                let base = p[i].interpolate(to: p[i + 1], fraction: t)
                let k = h[i] * h[i] * t * (t - 1) / 6
                let left = k * (2 - t), rightWeight = k * (1 + t)
                return CGPoint(
                    x: base.x + second[i].x * left + second[i + 1].x * rightWeight,
                    y: base.y + second[i].y * left + second[i + 1].y * rightWeight)
            }
            // Approximate the tangent used for a normal-offset pin. Predict
            // the next sample with the previous segment's velocity, then
            // limit the prediction error in display space at a bend.
            let pixel = 1 / zoom
            var stride = 12 * pixel
            var arc: CGFloat = 0
            var velocity: CGPoint?
            var previous = p[0]
            var sampled = [previous]
            guideDistances = [0]
            for _ in 0..<8192 {
                let next = arc + stride
                if next >= extent || sampled.count >= 4095 { break }
                let point = evaluate(next)
                let vx = (point.x - previous.x) / stride, vy = (point.y - previous.y) / stride
                var proposed = stride
                if let velocity {
                    let miss = max(abs(vx - velocity.x), abs(vy - velocity.y)) * stride * zoom
                    if miss > 0.3, stride > pixel {
                        stride = max(pixel, stride * 0.3 / miss)
                        continue
                    }
                    proposed = miss < 0.15 ? stride * 1.4 : stride * (0.225 / 4) / miss
                }
                sampled.append(point)
                guideDistances.append(next)
                previous = point
                velocity = CGPoint(x: vx, y: vy)
                arc = next
                stride = max(0.01 * pixel, proposed)
            }
            sampled.append(p[n - 1])
            guideDistances.append(extent)
            return sampled
        }
        var result = [p[0]]
        guideDistances = [0]
        var cursor: CGFloat = 0
        let budget = max(2, 2048 / n)
        for i in 0..<(n - 1) {
            // Chord conversions can shift an exact multiple of five by a
            // few ulps. Keep the same subdivision and normal at an image
            // anchor, up to the precision of a large map coordinate.
            let intervals = ceil((h[i] - 1e-7) / 5)
            let count = min(budget, max(4, Int(min(128, intervals))))
            let factor = h[i] * h[i] / 6
            for k in 1..<count {
                let t = CGFloat(k) / CGFloat(count)
                let a = 1 - t
                let s = factor * (a * a * a - a), u = factor * (t * t * t - t)
                let linear = p[i].interpolate(to: p[i + 1], fraction: t)
                let x = linear.x + s * second[i].x + u * second[i + 1].x
                let y = linear.y + s * second[i].y + u * second[i + 1].y
                result.append(CGPoint(x: x, y: y))
                guideDistances.append(cursor + h[i] * t)
            }
            result.append(p[i + 1])
            cursor += h[i]
            guideDistances.append(cursor)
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
