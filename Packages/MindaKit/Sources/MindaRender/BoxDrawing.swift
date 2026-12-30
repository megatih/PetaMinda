import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

enum BoxDrawing {
    static func path(for idea: Idea, box: BoxGeometry) -> CGPath {
        let inside = box.content
        if let symbol = idea.flowSymbol { return FlowDrawing(symbol, in: inside).border }
        let frame = box.envelope
        let path = CGMutablePath()
        switch idea.style.shape {
        case "boxEllipse", "ellipse":
            return CGPath(ellipseIn: frame, transform: nil)
        case "boxWaveRectangle":
            let rise = inside.width / 16
            let left = inside.minX, right = inside.maxX
            let top = inside.minY - rise, bottom = inside.maxY + rise
            path.move(to: CGPoint(x: left, y: top))
            let c1 = left + 6 * rise, c2 = right - 6 * rise
            path.addCurve(
                to: CGPoint(x: right, y: top),
                control1: CGPoint(x: c1, y: top - 2 * rise), control2: CGPoint(x: c2, y: top + 2 * rise))
            path.addLine(to: CGPoint(x: right, y: bottom))
            path.addCurve(
                to: CGPoint(x: left, y: bottom),
                control1: CGPoint(x: c2, y: bottom + 2 * rise), control2: CGPoint(x: c1, y: bottom - 2 * rise))
        case "boxCallout":
            let unit = box.corner
            let r = idea.style.rounded ? unit : 0
            let x = inside.minX, y = inside.minY, right = inside.maxX, bottom = inside.maxY
            func turn(_ x: CGFloat, _ y: CGFloat, _ dx: CGFloat, _ dy: CGFloat) {
                path.addQuadCurve(to: CGPoint(x: x + dx, y: y + dy), control: CGPoint(x: x, y: y))
            }
            path.move(to: CGPoint(x: x + r, y: y))
            path.addLine(to: CGPoint(x: right - r, y: y))
            turn(right, y, 0, r)
            path.addLine(to: CGPoint(x: right, y: bottom - r))
            turn(right, bottom, -r, 0)
            path.addLine(to: CGPoint(x: x + 2 * unit, y: bottom))
            path.addLine(to: CGPoint(x: x + unit * 1.5, y: frame.maxY))
            path.addLine(to: CGPoint(x: x + unit, y: bottom))
            path.addLine(to: CGPoint(x: x + r, y: bottom))
            turn(x, bottom, 0, -r)
            path.addLine(to: CGPoint(x: x, y: y + r))
            turn(x, y, r, 0)
        case "boxExplosion":
            let radiusX = inside.width * 13 / 15
            let radiusY = inside.height
            let center = inside.center
            func vertex(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: center.x + x * radiusX, y: center.y + y * radiusY)
            }
            var burst: CGPath = CGMutablePath()
            for i in 0..<12 {
                let angle = CGFloat(i) * .pi / 6
                let x = cos(angle), y = sin(angle)
                let diagonal: CGFloat = (x >= -0.00001) == (y >= -0.00001) ? -1 : 1
                let ray = CGPath.path(
                    [vertex(x, y), vertex(1 / 3, diagonal / 3), vertex(-1 / 3, -diagonal / 3)], close: true)
                burst = i == 0 ? ray : burst.union(ray)
            }
            return burst
        case "boxStar", "boxStarFive":
            let points = idea.style.shape == "boxStarFive" ? 5 : 8
            let center = frame.center
            for i in 0..<(points * 2) {
                let theta = .pi * CGFloat(i) / CGFloat(points) - .pi / 2
                let outer = i.isMultiple(of: 2)
                let rx = frame.width * (outer ? 0.5 : 0.33)
                let ry = frame.height * (outer ? 0.5 : 0.33)
                let point = CGPoint(x: center.x + cos(theta) * rx, y: center.y + sin(theta) * ry)
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        case "boxCloud":
            let lobes = CGMutablePath()
            func scallop(_ x: CGFloat, _ y: CGFloat) {
                lobes.addEllipse(in: CGRect(x: x - 17.5, y: y - 17.5, width: 35, height: 35))
            }
            let inset = min(2.5, inside.width / 2)
            let countX = min(160, max(1, Int((inside.width - 2 * inset) / 30 + 0.5)))
            let countY = min(160, max(1, Int(inside.height / 30 + 0.5)))
            for n in 0...countX {
                let x = inside.minX + inset + (inside.width - 2 * inset) * CGFloat(n) / CGFloat(countX)
                scallop(x, inside.minY)
                scallop(x, inside.maxY)
            }
            for n in 1..<countY {
                let y = inside.minY + inside.height * CGFloat(n) / CGFloat(countY)
                scallop(inside.minX + inset, y)
                scallop(inside.maxX - inset, y)
            }
            return CGPath(rect: inside, transform: nil).union(lobes)
        case "boxBracket", "boxCurlyBracket":
            for side: CGFloat in [-1, 1] {
                let x = inside.midX + side * inside.width / 2
                let outside = frame.midX + side * frame.width / 2
                path.move(to: CGPoint(x: x, y: inside.minY))
                path.addCurve(
                    to: CGPoint(x: x, y: inside.maxY),
                    control1: CGPoint(x: outside, y: inside.minY),
                    control2: CGPoint(x: outside, y: inside.maxY))
            }
            return path
        default:
            let limit = min(inside.width, inside.height) / 3
            let radius: CGFloat = idea.style.rounded ? min(idea.kind == .central ? 23 : 11, limit) : 0
            return CGPath(roundedRect: inside, cornerWidth: radius, cornerHeight: radius, transform: nil)
        }
        path.closeSubpath()
        return path
    }
}
