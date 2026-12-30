import CoreGraphics
import Foundation

extension MarkerDrawing {
    mutating func compose(_ marker: MapMarker) {
        switch marker {
        case .one, .two, .three, .four, .five, .question, .exclaim, .plus:
            let urgent = marker == .exclaim
            oval(1, 1, 30, 30, urgent ? "#B61F32" : blue)
            oval(1.5, 1.5, 29, 27, urgent ? red : sky)
            oval(6, 3, 18, 5, urgent ? "#FF9688" : "#80D9FF")
            let title: [MapMarker: String] = [
                .one: "1", .two: "2", .three: "3", .four: "4", .five: "5", .question: "?", .exclaim: "!",
                .plus: "+",
            ]
            text(title[marker] ?? "?", 7, 7, 18, 18, white)
        case .alert:
            oval(1, 1, 30, 30, gold, orange, 0.75)
            for petal in 0..<3 {
                let angle = CGFloat(petal) * 2 * .pi / 3
                let center = CGPoint(x: 16, y: 16)
                let arc = CGMutablePath()
                arc.move(to: center)
                arc.addArc(
                    center: center, radius: 14.4, startAngle: angle + .pi, endAngle: angle + 4 * .pi / 3,
                    clockwise: false)
                arc.closeSubpath()
                paint(arc, night)
            }
            oval(11.2, 11.2, 9.6, 9.6, gold)
            oval(13, 13, 6, 6, night)
        case .tick:
            line([4, 16, 12, 25, 28, 6], green, 7)
            line([4, 15, 12, 23, 28, 5], grass, 5)
            line([12, 21, 28, 4], lime, 1.2)
        case .cross:
            for path: [CGFloat] in [[5, 6, 27, 27], [27, 6, 5, 27]] {
                line(path, "#A62D33", 7)
                line(path, red, 5.2)
            }
        case .star:
            rosette(5, 15, 8, gold, "#DA8600")
            fill([16, 5, 14, 13, 6, 13, 13, 16], "#FFF48B")
        case .magnify:
            line([18, 18, 28, 28], night, 6)
            line([18, 17, 28, 27], gray, 3)
            oval(2, 2, 21, 21, "#CCF3FF", gray, 2.4)
            oval(6, 6, 13, 13, "#82D2F0")
            line([7, 11, 10, 8, 13, 7], white, 2.4)
        case .left, .right:
            let x: CGFloat = marker == .right ? 1 : -1
            line([16 - 13 * x, 16, 16 + 12 * x, 16], navy, 6)
            line([16 + 4 * x, 6, 16 + 13 * x, 16, 16 + 4 * x, 26], navy, 6)
            line([16 - 13 * x, 15, 16 + 11 * x, 15], sky, 3)
            line([16 + 4 * x, 5, 16 + 13 * x, 15, 16 + 4 * x, 25], sky, 3)
        case .greenFlag, .redFlag, .orangeFlag:
            let base = marker == .redFlag ? red : (marker == .orangeFlag ? orange : green)
            let fabric = marker == .redFlag ? rose : (marker == .orangeFlag ? gold : lime)
            oval(1, 27, 10, 4, pale)
            line([6, 30, 6, 4], gray, 2.4)
            oval(4.2, 1.8, 3.6, 3.6, night)
            let cloth = CGMutablePath()
            cloth.move(to: CGPoint(x: 7, y: 5))
            cloth.addCurve(
                to: CGPoint(x: 29, y: 6), control1: CGPoint(x: 16, y: 1), control2: CGPoint(x: 21, y: 12))
            cloth.addLine(to: CGPoint(x: 29, y: 22))
            cloth.addCurve(
                to: CGPoint(x: 7, y: 21), control1: CGPoint(x: 19, y: 27), control2: CGPoint(x: 15, y: 16))
            cloth.closeSubpath()
            paint(cloth, fabric, base, 1.5)
            fill([16, 6, 20, 8, 20, 22, 16, 20], base)
        case .calendar, .july, .january, .sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday:
            box(3, 5, 26, 25, 4, pale, gray, 1.4)
            box(3, 4, 26, 9, 3, rose, red)
            for x: CGFloat in [8, 16, 24] { line([x, 2, x, 7], night, 2.4) }
            if marker == .calendar {
                for y: CGFloat in [17, 24] {
                    for x: CGFloat in [7, 14, 21] { box(x, y, 4, 3, 0.6, teal) }
                }
            } else {
                text(String(marker.name.prefix(3)).uppercased(), 5, 15, 22, 10, night)
            }
        case .clock, .alarm, .timer:
            if marker == .alarm {
                oval(1, 2, 10, 9, red)
                oval(21, 2, 10, 9, red)
                line([6, 30, 12, 21, 20, 21, 26, 30], night, 2)
            }
            let inset: CGFloat = marker == .clock ? 1 : 3
            let drop: CGFloat = marker == .timer ? 2 : 0
            if marker == .timer { box(12, 0, 8, 6, 1, gray) }
            oval(inset, inset + drop, 32 - 2 * inset, 32 - 2 * inset, marker == .clock ? sky : gray)
            oval(5, 5 + drop, 22, 22, "#FFF2D8", blue)
            line([16, 8 + drop, 16, 16 + drop, 22, 18 + drop], navy, 1.8)
            line([16, 16 + drop, 11, 23 + drop], red, 1)
            oval(14.4, 14.4 + drop, 3.2, 3.2, orange)
        case .approval, .disapproval:
            let outline: [CGFloat] = [
                8, 14, 12, 11, 16, 3, 19, 2, 21, 5, 19, 12, 28, 12, 30, 15, 27, 26, 23, 29, 9, 27,
            ]
            let points = outline.enumerated().map {
                marker == .disapproval && !$0.offset.isMultiple(of: 2) ? 32 - $0.element : $0.element
            }
            fill(points, peach, brown, 1.5)
            box(1, marker == .approval ? 13 : 3, 8, 16, 2, marker == .approval ? green : red)
            for y: CGFloat in [16, 20, 24] {
                let yy = marker == .approval ? y : 32 - y
                line([23, yy, 27, yy], tan, 1)
            }
        case .man, .woman, .pair, .group, .team, .family, .coat, .tie, .graduate, .address, .chat:
            people(marker)
        case .page, .note, .report, .board, .list, .landscape, .picture, .alphabet, .book, .books, .comment,
            .commentGroup, .brush, .chart, .pie, .growth, .decline:
            paper(marker)
        case .safe, .key, .dollar, .pound, .money, .cash, .briefcase, .judge, .scales, .org, .network, .factory,
            .museum, .home:
            work(marker)
        case .plane, .truck, .meal, .tree, .leaf, .globe, .syringe, .firstAid, .lab, .math, .energy:
            world(marker)
        case .phone, .tools, .monitor, .gear, .movie, .speaker, .tv:
            devices(marker)
        }
    }
}
