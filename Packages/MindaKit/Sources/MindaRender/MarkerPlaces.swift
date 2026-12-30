import CoreGraphics
import Foundation

extension MarkerDrawing {
    mutating func work(_ marker: MapMarker) {
        switch marker {
        case .org, .network:
            line([16, 8, 16, 15, 5, 15, 5, 22], gray, 2)
            line([16, 15, 27, 15, 27, 22], gray, 2)
            line([16, 15, 16, 22], gray, 2)
            box(10, 2, 12, 9, 2, blue, navy)
            for x: CGFloat in [1, 12, 23] { box(x, 21, 8, 8, 2, marker == .org ? grass : orange) }
        case .factory:
            box(23, 3, 6, 20, 1, gray, night)
            box(23, 5, 6, 3, 1, red)
            fill([2, 29, 2, 15, 12, 9, 12, 15, 22, 9, 22, 15, 30, 15, 30, 29], orange, brown)
            for x: CGFloat in [5, 12, 19] { box(x, 19, 5, 6, 0.5, pale, gray) }
        case .home:
            box(6, 12, 20, 17, 1, "#FFE2BF", tan)
            box(21, 4, 4, 9, 1, brown)
            fill([1, 15, 16, 2, 31, 15, 27, 17, 16, 8, 5, 17], rose, red)
            box(13, 18, 6, 11, 0.5, brown)
            box(8, 18, 4, 5, 1, sky)
            box(20, 18, 4, 5, 1, sky)
        case .museum:
            box(4, 11, 24, 15, 0, gray)
            for x: CGFloat in [5, 11, 17, 23] { box(x, 11, 4, 16, 1, pale) }
            fill([1, 11, 16, 2, 31, 11], pale, night)
            line([4, 26, 28, 26], gray, 3)
            line([2, 30, 30, 30], night, 2)
        case .dollar, .pound, .money:
            if marker == .money {
                box(1, 7, 30, 22, 3, green, night)
                box(2, 4, 28, 20, 2, lime, green)
            }
            oval(4, 3, 25, 26, gold, orange, 1.7)
            oval(7, 6, 19, 20, "#FFE17A", orange)
            text(marker == .pound ? "£" : "$", 9, 8, 14, 16, brown)
        case .cash:
            for y: CGFloat in [11, 7, 3] {
                box(2, y, 28, 17, 1.5, "#D7EAA5", green, 1.3)
                oval(10, y + 2, 12, 13, green)
            }
            text("$", 12, 6, 8, 10, white)
        case .briefcase:
            box(10, 2, 12, 9, 2, white, brown, 3)
            box(2, 7, 28, 22, 3, "#BD5B36", brown)
            box(2, 7, 28, 11, 3, "#DE7746", brown)
            box(13, 15, 6, 7, 1, gold, brown)
        case .scales:
            line([6, 8, 26, 8], night, 2)
            line([16, 3, 16, 27], tan, 3)
            line([8, 28, 24, 28], brown, 3)
            for x: CGFloat in [6, 26] {
                line([x - 5, 19, x, 8, x + 5, 19], gray, 1.4)
                fill([x - 5, 19, x + 5, 19, x + 3, 23, x - 3, 23], gold, orange)
            }
        case .judge:
            line([9, 9, 28, 26], brown, 5)
            line([14, 4, 4, 16], tan, 9)
            line([17, 7, 11, 2], brown, 4)
            line([7, 20, 1.8, 15], brown, 4)
            box(1, 24, 17, 6, 2, brown)
        case .safe:
            box(2, 2, 28, 28, 4, gray, night)
            box(6, 6, 21, 20, 2, pale, night, 1.4)
            oval(11, 11, 11, 11, night)
            line([16, 16, 20, 13], white, 2)
            for y: CGFloat in [10, 20] { box(3, y, 5, 4, 1, navy) }
        default:
            line([12, 18, 27, 4], orange, 7)
            line([12, 17, 27, 3], gold, 5)
            line([23, 8, 27, 13], gold, 4)
            oval(2, 14, 16, 16, gold, orange)
            oval(6, 18, 7, 7, white, orange)
        }
    }

    mutating func world(_ marker: MapMarker) {
        switch marker {
        case .tree:
            line([16, 30, 16, 13], brown, 5)
            oval(2, 9, 16, 14, green)
            oval(15, 8, 15, 16, green)
            oval(6, 1, 20, 18, grass)
            oval(9, 5, 8, 6, lime)
            line([11, 15, 16, 21, 23, 16], brown, 1.8)
        case .leaf:
            let leaf = CGMutablePath()
            leaf.move(to: CGPoint(x: 7, y: 25))
            leaf.addQuadCurve(to: CGPoint(x: 29, y: 2), control: CGPoint(x: 2, y: 5))
            leaf.addQuadCurve(to: CGPoint(x: 7, y: 25), control: CGPoint(x: 30, y: 30))
            paint(leaf, lime, green, 1.3)
            line([2, 30, 21, 11], green, 2)
        case .globe:
            oval(1, 1, 30, 30, sky, navy)
            fill([5, 7, 12, 2, 20, 3, 17, 9, 19, 13, 12, 13, 10, 18, 5, 13], lime, green)
            fill([11, 16, 22, 17, 24, 22, 20, 25, 17, 30, 15, 22, 11, 21], grass, green)
            fill([24, 6, 28, 10, 30, 17, 26, 16, 23, 12], grass, green)
        case .plane:
            fill(
                [
                    2, 9, 5, 7, 18, 11, 27, 2, 30, 2, 30, 6, 21, 15, 26, 28, 23, 30, 16, 19, 9, 25, 9, 30, 7, 31,
                    4, 26, 1, 23, 2, 21, 7, 21, 13, 15,
                ], pale, navy, 1.4)
            line([9, 22, 27, 5], sky, 2.4)
        case .truck:
            box(1, 5, 19, 19, 2, pale, gray)
            fill([20, 11, 27, 11, 31, 17, 31, 24, 20, 24], blue, navy)
            fill([22, 13, 26, 13, 29, 17, 22, 17], white)
            for x: CGFloat in [8, 24] { oval(x - 4, 21, 8, 8, night); oval(x - 2, 23, 4, 4, gray) }
        case .energy:
            fill([18, 1, 5, 18, 14, 18, 11, 31, 27, 12, 18, 12, 23, 1], gold, orange, 1.5)
        case .meal:
            oval(4, 5, 24, 24, pale, gray)
            oval(8, 9, 16, 16, white, blue)
            line([2, 4, 2, 28], gray, 2)
            line([30, 4, 29, 28], gray, 2)
            oval(9, 11, 8, 10, grass)
            oval(16, 14, 6, 7, rose)
        case .firstAid:
            box(10, 2, 12, 9, 2, pale, gray, 2)
            box(2, 7, 28, 22, 4, pale, gray)
            line([16, 12, 16, 24], red, 5)
            line([10, 18, 22, 18], red, 5)
        case .syringe:
            line([2, 30, 24, 8], gray, 1.6)
            line([11, 21, 21, 11], blue, 9)
            line([12, 20, 20, 12], sky, 6)
            line([17, 7, 25, 15], navy, 2)
            line([23, 9, 28, 4], gray, 4)
            line([25, 1, 31, 7], night, 2)
        case .lab:
            for x: CGFloat in [8, 23] {
                box(x - 5, 5, 10, 25, 5, pale, gray)
                box(x - 4, 15, 8, 14, 4, x == 8 ? sky : grass)
                line([x - 6, 4, x + 6, 4], gray, 3)
                oval(x - 2, 18, 3, 3, white)
            }
        default:
            box(4, 2, 24, 28, 2, navy, night)
            box(7, 5, 18, 7, 1, pale)
            for (i, mark) in ["+", "−", "×", "="].enumerated() {
                text(mark, i % 2 == 0 ? 8 : 18, i < 2 ? 14 : 22, 6, 6, i == 3 ? gold : white)
            }
        }
    }
}
