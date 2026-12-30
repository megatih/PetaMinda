import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// Place marks by distance along the same centerline the label and hit testing
/// use. All geometry stays in document coordinates, including decorative marks.
struct BranchPainting {
    let curve: Curve
    let start: CGFloat
    let end: CGFloat
    let visibleStart: CGFloat

    private func radius(_ t: CGFloat) -> CGFloat {
        let width = (1 - t) * start + t * end
        return max(width * 0.5, min(3.4, 0.9 + width * 0.9))
    }

    private func point(_ t: CGFloat, _ shift: CGFloat = 0) -> CGPoint {
        curve.at(t).offset(radius(t) * shift)
    }

    private func repeats(_ gap: CGFloat, max limit: Int = 64) -> Int {
        min(limit, max(1, Int(min(1024, curve.length / gap).rounded())))
    }

    private func edge(_ a: CGFloat, _ b: CGFloat, _ offset: (CGFloat) -> CGFloat) -> [CGPoint] {
        let steps = max(1, Int(CGFloat(repeats(3, max: 172)) * (b - a)))
        return (0...steps).map { index in
            let t = a + (b - a) * CGFloat(index) / CGFloat(steps)
            return point(t, offset(t))
        }
    }

    private func band(
        _ color: CGColor, _ top: CGFloat, _ bottom: CGFloat,
        from a: CGFloat = 0, to b: CGFloat = 1
    ) -> Graphic {
        let points = edge(a, b) { _ in top } + edge(a, b) { _ in bottom }.reversed()
        return .shape(.path(points, close: true), color)
    }

    private func polygon(_ points: [(CGFloat, CGFloat)], _ color: CGColor) -> Graphic {
        .shape(.path(points.map { point($0.0, $0.1) }, close: true), color)
    }

    private func stripes(_ count: Int, low: CGFloat, high: CGFloat, color: CGColor) -> Graphic {
        let parts = CGMutablePath()
        for n in 0..<count {
            let from = CGFloat(n) / CGFloat(count)
            let to = (CGFloat(n) + 0.55) / CGFloat(count)
            parts.addLines(between: [point(from, low), point(to, low), point(to, high), point(from, high)])
            parts.closeSubpath()
        }
        return .shape(parts, color)
    }

    private func flecks(_ ink: CGColor, spray: Bool) -> Graphic {
        let count = repeats(spray ? 7 : 10)
        let dots = CGMutablePath()
        for n in 0..<count {
            let value = CGFloat(n)
            let t = (value + 0.5) / CGFloat(count)
            let offset = spray ? sin(value * 2.15) * 1.28 : 0
            let side = min(
                curve.length / CGFloat(count) * 0.88, radius(t) * (spray ? 0.9 + 0.43 * cos(value * 6.9) : 2))
            dots.addEllipse(in: CGRect(center: point(t, offset), size: CGSize(width: side, height: side)))
        }
        return .shape(dots, ink)
    }

    private func texture(_ ink: CGColor, cross: Bool) -> Graphic {
        let count = repeats(cross ? 10 : 6)
        let marks = CGMutablePath()
        for n in 0..<count {
            let a = CGFloat(n) / CGFloat(count), b = CGFloat(n + 1) / CGFloat(count)
            marks.move(to: point(a, 1))
            marks.addLine(to: point(b, -1))
            if cross {
                marks.move(to: point(a, -1))
                marks.addLine(to: point(b, 1))
            }
        }
        return .line(marks, ink, 1.2, false)
    }

    private func quill(_ ink: CGColor, rough: Bool) -> [Graphic] {
        let length = min(540, curve.length)
        return [-1, 0, 1].map { i -> Graphic in
            let y = CGFloat(i)
            let parts = edge(0, 1) { t in
                let s = t * length
                let drift = sin(s * 0.082 + y) * 0.19 + sin(s * 0.029 + y) * 0.14
                let grain = cos(s * (0.51 + y * 0.29)) * 0.1 + sin(s * 1.44) * 0.03
                return y * (rough ? 0.54 : 0.69) + drift + grain + cos(0.13 * s - y * 2) * 0.22
            }
            let width: CGFloat = rough ? (i == 0 ? 1.5 : 0.79) : (i == 0 ? 2.55 : 1)
            return .line(.path(parts), ink, width, false)
        }
    }

    private func arrow(at t: CGFloat, width: CGFloat, ink: CGColor) -> Graphic {
        let from = t - width
        let r = min(radius(from) + 3.7, max(width * curve.length * 0.53, radius(from)))
        let p = curve.at(from)
        return .shape(.path([p.offset(r), point(t), p.offset(-r), point(t - width * 0.72)], close: true), ink)
    }

    private var remaining: CGFloat { max(0.06, 1 - visibleStart) }

    private func pencil(_ ink: CGColor, _ light: CGColor) -> [Graphic] {
        let nib = min(remaining * 0.33, 17 / curve.length)
        let trim = min(remaining * 0.085, 5 / curve.length)
        let top = 1 - nib
        let bandStart = min(visibleStart, top - trim * 2) + trim
        let lead = CGColor.mapColor("#283547")
        return [
            band(ink, 1, -1, to: top),
            band(light, 0.75, 0.36, to: top),
            band(lead, -0.76, -1, to: top),
            band(light, 1, -1, from: bandStart, to: bandStart + trim),
            polygon([(top, 1), (1, 0), (top, -1), (top - trim * 0.65, 0)], .mapColor("#E4AF71")),
            polygon([(1 - nib * 0.38, 0.45), (1, 0), (1 - nib * 0.38, -0.45)], lead),
        ]
    }

    private func pointer(_ ink: CGColor, _ light: CGColor) -> [Graphic] {
        let tip = min(remaining * 0.57, 28 / curve.length)
        let a = 1 - tip, cuff = a + tip * 0.22
        let up: CGFloat = (curve.points.last?.x ?? 0) < (curve.points.first?.x ?? 0) ? -1 : 1
        let hand: [(CGFloat, CGFloat)] = [
            (0, 0.92), (0.26, 1.54), (0.54, 1.55), (0.68, 1.24), (0.96, 1.22),
            (1, 0.97), (1, 0.65), (0.95, 0.46), (0.58, 0.46), (0.68, 0.18),
            (0.65, -0.26), (0.58, -0.29), (0.61, -0.7), (0.54, -0.96), (0.49, -0.96),
            (0.47, -1.3), (0.39, -1.5), (0.2, -1.47), (0, -0.86),
        ]
        return [
            band(ink, 1, -1, to: cuff),
            band(light, 1.07, -1.07, from: a, to: cuff - tip * 0.05),
            polygon(hand.map { (cuff + $0.0 * (1 - cuff), up * $0.1) }, ink),
            polygon(
                [
                    (cuff, 0.34 * up), (cuff + tip * 0.24, up), (cuff + tip * 0.47, 0.82 * up),
                    (cuff + tip * 0.26, 0.65 * up),
                ], light),
        ]
    }

    private func bolt(_ ink: CGColor) -> [Graphic] {
        let count = repeats(49)
        var zig = [point(0)]
        for i in 0..<count {
            let t = CGFloat(i) / CGFloat(count), d = 1 / CGFloat(count)
            zig += [
                point(t + d * 0.38, 1.32), point(t + d * 0.3, -0.64),
                point(t + d * 0.72, 0.71), point(t + d * 0.63, -1.35), point(t + d),
            ]
        }
        let width = max(1, min(3, (start + end) * 0.26))
        return [.line(.path(zig), ink, width, false)]
    }

    func paint(_ finish: BranchFinish, ink: CGColor) -> [Graphic] {
        guard curve.length >= 2 else {
            let d = max(1, start, end)
            let dot = CGRect(center: point(0), size: CGSize(width: d, height: d))
            return [.shape(CGPath(ellipseIn: dot, transform: nil), ink)]
        }
        let light = Self.accent(ink)
        let tip = min(remaining * 0.31, 15 / curve.length)
        switch finish {
        case .plain: return [band(ink, 1, -1)]
        case .outline, .boldOutline:
            let inset: CGFloat = finish == .outline ? 0.78 : 0.46
            let margin = min(0.12, 1.4 / curve.length)
            return [band(ink, 1, -1), band(light, inset, -inset, from: margin, to: 1 - margin)]
        case .parallel:
            return [band(ink, 1, 0.62), band(ink, 0.2, -0.2), band(ink, -0.62, -1)]
        case .road:
            return [band(ink, 1, -1), stripes(repeats(16), low: -0.18, high: 0.18, color: light)]
        case .dots:
            return [band(ink, 0.12, -0.12), flecks(ink, spray: false)]
        case .checkered:
            let count = repeats(11)
            return [
                band(ink, 1, 0), band(light, 0, -1),
                stripes(count, low: 0, high: 1, color: light), stripes(count, low: -1, high: 0, color: ink),
            ]
        case .lattice, .hatched:
            return [
                band(light, 1, -1), texture(ink, cross: finish == .lattice), band(ink, 1, 0.78),
                band(ink, -0.78, -1),
            ]
        case .brush:
            return [band(ink, 0.57, -0.57)] + quill(ink, rough: false)
        case .splash:
            return [band(ink, 0.67, -0.59), flecks(ink, spray: true)]
        case .sketched: return quill(ink, rough: true)
        case .arrow:
            return [band(ink, 0.85, -0.85, to: 1 - tip * 0.48), arrow(at: 1, width: tip, ink: ink)]
        case .arrows:
            return [band(ink, 0.55, -0.55, to: 1 - tip * 0.48)]
                + [0, 1, 2].map {
                    arrow(at: 1 - remaining * CGFloat($0) / 3, width: tip, ink: ink)
                }
        case .crayon: return quill(ink, rough: true) + [arrow(at: 1, width: tip, ink: ink)]
        case .lightning: return bolt(ink)
        case .pencil: return pencil(ink, light)
        case .pointer: return pointer(ink, light)
        }
    }

    private static func accent(_ ink: CGColor) -> CGColor {
        let c = ink.components ?? []
        guard c.count >= 3 else { return .mapColor("#F7F6F2") }
        let tint: CGFloat = c[0] * 0.21 + c[1] * 0.72 + c[2] * 0.07 > 0.72 ? 0.13 : 1
        func blend(_ index: Int) -> CGFloat { tint * 0.75 + c[index] * 0.25 }
        return CGColor(srgbRed: blend(0), green: blend(1), blue: blend(2), alpha: ink.alpha)
    }
}

public enum BranchSwatch {
    /// Uses the same primitives as a document. The caller supplies a flipped
    /// context and can scale to the current accessibility settings.
    public static func draw(_ finish: BranchFinish, ink: CGColor, in rect: CGRect, on context: CGContext) {
        guard rect.width > 1, rect.height > 1 else { return }
        let scale = min(rect.width / 148, rect.height / 24)
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: rect.midX, y: rect.midY)
        context.scaleBy(x: scale, y: scale)
        context.setLineJoin(.round)
        context.setLineCap(.round)
        let curve = Curve(points: [
            CGPoint(x: -68, y: 4), CGPoint(x: -29, y: 2), CGPoint(x: 16, y: -4), CGPoint(x: 68, y: -4),
        ])
        for graphic in BranchPainting(curve: curve, start: 9, end: 5, visibleStart: 0).paint(finish, ink: ink) {
            graphic.draw(in: context)
        }
    }
}
