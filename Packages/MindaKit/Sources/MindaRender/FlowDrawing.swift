import CoreGraphics
import MindaCore

/// Flow symbols use a normalized rectangle so a resize keeps their vocabulary intact.
public struct FlowDrawing {
    public let border: CGPath
    public let detail: CGPath

    public init(_ symbol: FlowSymbol, in r: CGRect) {
        let shape = CGMutablePath()
        let lines = CGMutablePath()
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
        }
        func segment(_ a: CGPoint, _ b: CGPoint) {
            lines.move(to: a)
            lines.addLine(to: b)
        }
        switch symbol {
        case .terminal:
            let radius = min(r.width, r.height) / 2
            shape.addRoundedRect(in: r, cornerWidth: radius, cornerHeight: radius)
        case .process: shape.addRect(r)
        case .decision: shape.addLines(between: [p(0, 0.5), p(0.5, 0), p(1, 0.5), p(0.5, 1)])
        case .data: shape.addLines(between: [p(0, 1), p(0.16, 0), p(1, 0), p(0.84, 1)])
        case .database:
            let cap = CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * 0.26)
            shape.move(to: p(0, 0.13))
            shape.addCurve(to: p(1, 0.13), control1: p(0, -0.043), control2: p(1, -0.043))
            shape.addLine(to: p(1, 0.87))
            shape.addCurve(to: p(0, 0.87), control1: p(1, 1.043), control2: p(0, 1.043))
            lines.addEllipse(in: cap)
        case .document:
            shape.addLines(between: [p(0, 0), p(1, 0), p(1, 0.88)])
            shape.addCurve(to: p(0, 0.88), control1: p(0.6, 0.53), control2: p(0.4, 1.23))
        case .disk:
            shape.move(to: p(0.1, 0))
            shape.addLine(to: p(0.9, 0))
            shape.addCurve(to: p(0.9, 1), control1: p(1.032, 0), control2: p(1.032, 1))
            shape.addLine(to: p(0.1, 1))
            shape.addCurve(to: p(0.1, 0), control1: p(-0.032, 1), control2: p(-0.032, 0))
            lines.addEllipse(in: CGRect(x: r.minX, y: r.minY, width: r.width * 0.2, height: r.height))
        case .merge: shape.addLines(between: [p(0, 0), p(1, 0), p(0.5, 1)])
        case .junction, .connector:
            shape.addEllipse(in: r)
            if symbol == .junction {
                segment(p(0.5, 0), p(0.5, 0.28))
                segment(p(0.5, 0.72), p(0.5, 1))
                segment(p(0, 0.5), p(0.18, 0.5))
                segment(p(0.82, 0.5), p(1, 0.5))
            }
        case .predefined:
            shape.addRect(r)
            segment(p(0.08, 0), p(0.08, 1))
            segment(p(0.92, 0), p(0.92, 1))
        }
        shape.closeSubpath()
        border = shape
        detail = lines
    }
}
