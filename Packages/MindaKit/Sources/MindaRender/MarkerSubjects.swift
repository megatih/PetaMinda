import CoreGraphics
import Foundation

extension MarkerDrawing {
    mutating func person(
        _ x: CGFloat, _ bottom: CGFloat, _ size: CGFloat, shirt: String, hair: String, skin: String,
        long: Bool = false
    ) {
        func a(_ p: CGFloat) -> CGFloat { x + p * size }
        func b(_ p: CGFloat) -> CGFloat { bottom - p * size }
        if long { box(a(-8), b(26), 16 * size, 19 * size, 7 * size, hair) }
        box(a(-10), b(12), 20 * size, 12 * size, 4 * size, shirt, night, 0.75 * size)
        fill([a(-5), b(12), a(5), b(12), x, b(7)], white)
        oval(a(-6.5), b(26), 13 * size, 15 * size, skin, hair, 0.8 * size)
        fill([a(-7), b(19), a(-7), b(24), a(-2), b(27), a(4), b(26), a(7), b(23), a(6), b(18), x, b(22)], hair)
        if size >= 0.95 {
            for sign: CGFloat in [-1, 1] { oval(a(2.4 * sign - 0.7), b(19), 1.4 * size, 1.8 * size, night) }
            line([a(-1.5), b(15), x, b(14.4), a(1.5), b(15)], hair, size)
        }
    }

    mutating func people(_ marker: MapMarker) {
        switch marker {
        case .group, .team:
            person(8, 23, 0.69, shirt: gold, hair: night, skin: tan)
            person(24, 23, 0.69, shirt: grass, hair: brown, skin: peach, long: true)
            person(16, 30, 0.87, shirt: marker == .group ? blue : violet, hair: brown, skin: peach)
        case .pair, .family:
            person(11, 29, 0.96, shirt: teal, hair: brown, skin: tan, long: true)
            person(23, 30, marker == .pair ? 0.81 : 0.60, shirt: orange, hair: night, skin: peach)
        case .chat:
            person(8, 30, 0.65, shirt: blue, hair: night, skin: peach)
            person(24, 30, 0.60, shirt: orange, hair: brown, skin: tan, long: true)
            box(7, 1, 21, 10, 4, sky, navy)
            fill([12, 10, 17, 10, 12, 15], sky)
            for x: CGFloat in [12, 17, 22] { oval(x - 1, 5, 2, 2, white) }
        case .address:
            box(4, 2, 24, 28, 3, orange, brown)
            box(8, 4, 17, 23, 2, white)
            for y: CGFloat in [7, 16, 25] { line([1, y, 6, y], night, 2.8) }
            person(16, 25, 0.70, shirt: teal, hair: night, skin: peach)
        default:
            let dress = marker == .woman
            let shirt = dress ? rose : marker == .coat ? pale : marker == .man ? blue : night
            person(16, 30, 1, shirt: shirt, hair: dress ? brown : night, skin: peach, long: dress)
            if marker == .graduate {
                fill([2, 6, 16, 1, 30, 6, 16, 11], night)
                line([27, 7, 27, 16], gold, 2)
            } else if marker == .tie {
                fill([14, 22, 18, 22, 19, 28, 16, 30, 13, 28], red)
            } else if marker == .coat {
                line([19, 24, 25, 24], red, 2)
                line([22, 21, 22, 27], red, 2)
            }
        }
    }

    mutating func paper(_ marker: MapMarker) {
        switch marker {
        case .book:
            box(4, 3, 24, 27, 3, navy, night)
            box(5, 22, 22, 6, 2, pale)
            box(8, 3, 20, 19, 2, blue)
            box(11, 7, 13, 6, 1, white)
            fill([19, 23, 22, 23, 22, 31, 20, 29, 19, 31], red)
        case .books:
            for (x, y, ink): (CGFloat, CGFloat, String) in [(2, 6, blue), (11, 3, red)] {
                box(x, y, 8, 29 - y, 1.3, ink, night, 0.8)
                for yy in [y + 4, CGFloat(25)] { line([x + 2, yy, x + 6, yy], white, 2) }
            }
            fill([20, 8, 26, 6, 31, 27, 25, 29], gold, brown)
            line([23, 12, 26, 11], white)
        case .landscape, .picture:
            box(1, 4, 30, 24, 2, marker == .picture ? tan : white, gray)
            box(4, 7, 24, 18, 1, "#9EE4FF")
            oval(19, 8, 6, 6, gold)
            fill([4, 25, 4, 21, 12, 12, 18, 19, 22, 16, 28, 22, 28, 25], green)
            fill([4, 25, 14, 18, 24, 25], grass)
        case .comment, .commentGroup:
            if marker == .commentGroup {
                box(10, 13, 21, 14, 4, grass, green)
                fill([25, 24, 29, 31, 19, 26], grass)
            }
            box(1, 3, marker == .comment ? 30 : 24, 18, 6, sky, navy)
            fill([6, 18, 16, 18, 5, 27], sky)
            for x: CGFloat in [7, 13, 19] { oval(x - 1, 10, 3, 3, white) }
        case .brush:
            line([10, 22, 28, 4], brown, 6)
            line([10, 20, 28, 3], tan, 2)
            line([10, 23, 15, 18], gray, 7)
            fill([1, 30, 5, 21, 10, 20, 14, 24, 10, 29], teal, night)
            oval(3, 26, 5, 4, sky)
        case .growth, .decline:
            let up = marker == .growth
            let base = up ? green : red
            let ink = up ? lime : rose
            let coords: [CGFloat] = up ? [3, 25, 12, 16, 17, 19, 28, 7] : [3, 7, 12, 16, 17, 13, 28, 25]
            line(coords, base, 6)
            line(coords, ink, 3.5)
            fill(up ? [18, 3, 30, 3, 30, 15] : [18, 29, 30, 29, 30, 17], ink, base, 1.5)
        case .chart:
            box(2, 3, 28, 21, 2, white, gray, 1.2)
            for x: CGFloat in [8, 16, 24] { line([x, 6, x, 21], pale, 1) }
            line([5, 19, 11, 14, 16, 16, 25, 8], green, 2.6)
            line([16, 25, 16, 29], gray, 3)
            line([9, 30, 23, 30], night, 2)
        case .pie:
            oval(2, 3, 27, 27, sky, navy)
            fill([15, 16, 15, 2, 21, 3, 26, 7, 29, 12], gold, white, 1.4)
            fill([15, 16, 29, 12, 29, 19, 26, 25], red, white, 1.4)
        case .alphabet:
            text("A", 0, 2, 16, 18, red)
            text("B", 17, 2, 14, 18, green)
            text("C", 10, 16, 14, 15, blue)
        default:
            box(4, 2, 24, 28, 2, marker == .board ? tan : pale, gray)
            box(6, 5, 20, 22, 1, white)
            if marker == .list || marker == .board { box(10, 1, 12, 6, 2, gray, night) }
            if marker == .note {
                for x: CGFloat in [8, 13, 18, 23] { line([x, 1, x, 6], night) }
            }
            for y: CGFloat in [10, 16, 22] {
                if marker == .list {
                    line([7, y, 9, y + 2, 12, y - 2], green, 1.8)
                }
                line([marker == .list ? 15 : 9, y, 23, y], gray, 1.5)
            }
            if marker == .report {
                for i in 0..<3 {
                    let height = CGFloat(i + 1) * 4
                    box(CGFloat(12 + i * 6), 28 - height, 5, height, 0.8, [grass, orange, blue][i])
                }
            }
        }
    }
}
