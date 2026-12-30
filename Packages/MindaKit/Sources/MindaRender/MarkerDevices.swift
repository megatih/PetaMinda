import CoreGraphics
import Foundation

extension MarkerDrawing {
    mutating func devices(_ marker: MapMarker) {
        switch marker {
        case .phone:
            box(7, 1, 18, 30, 3, night, gray)
            box(9, 5, 14, 20, 1, sky)
            line([14, 3, 18, 3], white, 1.2)
            oval(14.5, 26, 3, 3, white)
        case .tools:
            line([4, 28, 26, 5], gray, 6)
            oval(19, 2, 11, 11, gray)
            oval(23, 1, 7, 7, white)
            line([6, 6, 27, 27], night, 3)
            line([17, 18, 27, 28], orange, 7)
            line([3, 3, 9, 9], gray, 5)
        case .monitor, .tv:
            if marker == .tv { line([9, 2, 16, 9, 23, 2], gray) }
            box(1, 6, 30, 19, 2, marker == .tv ? brown : night)
            box(4, 8, marker == .tv ? 20 : 24, 14, 1, sky)
            fill([4, 21, 4, 8, 21, 8], "#9CECFF")
            if marker == .tv {
                oval(26, 10, 3, 3, gold)
                oval(26, 17, 3, 3, white)
            }
            line([16, 25, 16, 29], gray, 4)
            line([9, 30, 23, 30], night)
        case .gear:
            rosette(10, 15, 11, gray, night)
            oval(7, 7, 18, 18, pale)
            oval(11, 11, 10, 10, night)
        case .movie:
            oval(2, 1, 27, 27, pale, night)
            oval(12, 11, 7, 7, gray)
            for i in 0..<6 {
                let angle = CGFloat(i) * .pi / 3
                oval(12.5 + 9 * cos(angle), 11.5 + 9 * sin(angle), 6, 6, night)
            }
            line([11, 28, 28, 28, 31, 30], gray, 2)
        default:
            fill([1, 11, 9, 11, 18, 3, 18, 29, 9, 21, 1, 21], sky, navy)
            box(1, 11, 7, 10, 1, navy)
            line([22, 11, 24, 16, 22, 21], blue, 2.5)
            line([26, 6, 30, 16, 26, 26], teal, 2.5)
        }
    }
}
