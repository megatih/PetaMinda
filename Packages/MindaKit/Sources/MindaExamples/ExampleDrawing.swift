import CoreGraphics
import MindaCore

enum ExampleSketch: String, Decodable, Sendable {
    case transit, campus, festival

    var description: String {
        switch self {
        case .transit: "Three equal dips in brightness at days 2, 14 and 26. Extend the curve to day 38."
        case .campus: "A route from the gate to the lift with alternative turns for rooms B2 and C2."
        case .festival: "Four overlapping petals joined at a gold centre. Adapt the mark for a banner or a ticket."
        }
    }

    func make() -> Sketch {
        var sketch = Sketch()
        sketch.paper = "#FFF9EB"
        func mark(_ tool: SketchTool, _ pts: [CGPoint], _ ink: String, _ text: String = "") {
            var paint = SketchPaint()
            paint.stroke = ink
            paint.width = 9
            paint.fontSize = 40
            paint.bold = true
            var points = pts
            if tool == .text, let anchor = pts.first {
                points.append(CGPoint(x: min(790, anchor.x + 165), y: anchor.y + 64))
            }
            var mark = SketchMark(tool, points: points, paint: paint)
            mark.text = text
            sketch.marks.append(mark)
        }
        let blue = "#163950", teal = "#007568", red = "#BE4032"
        switch self {
        case .transit:
            mark(.line, [CGPoint(x: 60, y: 40), CGPoint(x: 60, y: 370)], blue)
            mark(.line, [CGPoint(x: 60, y: 370), CGPoint(x: 770, y: 370)], blue)
            var curve = [CGPoint(x: 60, y: 100)]
            for i in 0...2 {
                let x = CGFloat(100 + 200 * i)
                curve += [
                    CGPoint(x: x - 24, y: 100), CGPoint(x: x - 12, y: 282), CGPoint(x: x + 12, y: 282),
                    CGPoint(x: x + 24, y: 100),
                ]
                mark(.text, [CGPoint(x: x - 18, y: 395)], blue, String(2 + 12 * i))
            }
            curve.append(CGPoint(x: 620, y: 100))
            mark(.pencil, curve, teal)
            mark(.text, [CGPoint(x: 642, y: 395)], red, "38?")
        case .campus:
            mark(
                .pencil,
                [
                    CGPoint(x: 70, y: 310), CGPoint(x: 320, y: 310), CGPoint(x: 320, y: 120),
                    CGPoint(x: 650, y: 120),
                ], teal)
            mark(.pencil, [CGPoint(x: 320, y: 310), CGPoint(x: 320, y: 420), CGPoint(x: 650, y: 420)], red)
            for (x, y, t) in [(45, 235, "Gate"), (345, 245, "Lift"), (640, 55, "B2"), (640, 345, "C2")] {
                mark(.text, [CGPoint(x: x, y: y)], blue, t)
            }
        case .festival:
            for (x, y, color) in [(235, 85, teal), (400, 85, red), (235, 250, red), (400, 250, teal)] {
                mark(.ellipse, [CGPoint(x: x, y: y), CGPoint(x: x + 165, y: y + 165)], color)
            }
            mark(.ellipse, [CGPoint(x: 340, y: 190), CGPoint(x: 460, y: 310)], "#CF8214")
        }
        return sketch
    }
}
