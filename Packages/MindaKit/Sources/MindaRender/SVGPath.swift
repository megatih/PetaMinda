import CoreGraphics
import Foundation
import MindaCore

enum SVGPath {
    /// Fixed, locale-independent precision without the formatting overhead
    /// of a general formatter for every glyph coordinate.
    static func number(_ n: CGFloat) -> String {
        guard n.isFinite, abs(n) < 1e13 else { return "0" }
        let units = Int((abs(n) * 10_000).rounded())
        if units == 0 { return "0" }
        let whole = String(units / 10_000)
        let sign = n < 0 ? "-" : ""
        if units % 10_000 == 0 { return sign + whole }
        var fraction = String(10_000 + units % 10_000).dropFirst()
        while fraction.last == "0" { fraction.removeLast() }
        return sign + whole + "." + fraction
    }

    static func string(_ path: CGPath) throws -> String {
        var data = ""
        func pair(_ p: CGPoint) -> String { number(p.x) + " " + number(p.y) }
        let limit = 16 * 1024 * 1024
        path.applyWithBlock { pointer in
            guard data.utf8.count <= limit else { return }
            let item = pointer.pointee
            let p = item.points
            switch item.type {
            case .moveToPoint: data += "M" + pair(p[0])
            case .addLineToPoint: data += "L" + pair(p[0])
            case .addQuadCurveToPoint: data += "Q" + pair(p[0]) + " " + pair(p[1])
            case .addCurveToPoint: data += "C" + pair(p[0]) + " " + pair(p[1]) + " " + pair(p[2])
            case .closeSubpath: data += "Z"
            @unknown default: break
            }
        }
        guard data.utf8.count <= limit else { throw MapError.limitExceeded }
        return data
    }
    static func color(_ ink: CGColor) -> String {
        let rgb: CGColor
        if ink.colorSpace?.name == CGColorSpace.sRGB {
            rgb = ink
        } else if let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
            let converted = ink.converted(to: sRGB, intent: .defaultIntent, options: nil)
        {
            rgb = converted
        } else {
            rgb = ink
        }
        guard let c = rgb.components, c.count >= 3 else { return "#000000" }
        func channel(_ k: Int) -> Int { Int((min(1, max(0, c[k])) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", channel(0), channel(1), channel(2))
    }
    static func paint(_ name: String, _ ink: CGColor) -> String {
        var result = " \(name)=\"\(color(ink))\""
        if ink.alpha < 1 { result += " \(name)-opacity=\"\(number(ink.alpha))\"" }
        return result
    }
    static func rect(_ box: CGRect) -> String {
        " x=\"\(number(box.minX))\" y=\"\(number(box.minY))\" width=\"\(number(box.width))\" height=\"\(number(box.height))\""
    }
    static func element(
        _ path: CGPath, fill: CGColor? = nil, stroke: CGColor? = nil, width: CGFloat = 0,
        pattern: LinePattern = .solid
    ) throws -> String {
        var attributes = fill.map { paint("fill", $0) } ?? " fill=\"none\""
        if let stroke, width > 0 {
            attributes += paint("stroke", stroke) + " stroke-width=\"\(number(width))\""
            let dash = pattern.dashes(width)
            if !dash.isEmpty { attributes += " stroke-dasharray=\"\(dash.map(number).joined(separator:" "))\"" }
        }
        return try "<path" + attributes + " d=\"" + string(path) + "\"/>"
    }
}

extension LinePattern {
    func dashes(_ width: CGFloat) -> [CGFloat] {
        switch self {
        case .solid: []
        case .dashed: [5 * width, 3 * width]
        case .dots: [width * 0.05, width * 2.4]
        case .dashDot: [6 * width, width * 2, width * 0.1, width * 2]
        }
    }
}
