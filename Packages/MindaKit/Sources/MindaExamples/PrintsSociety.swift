import CoreGraphics

extension PaperStudio {

    func pencil(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ scale: CGFloat = 1) {
        at(x, y, angle, scale) {
            box(.brick, -11, -65, 22, 107, 2)
            box(.coral, -10, -65, 14, 104, 2)
            box(.flame, -6, -63, 6, 104)
            cut(.ivory, -11, 40, .l(0, 70), .l(11, 40), .l(5, 36), .l(0, 40), .l(-6, 36))
            cut(.ink, -4, 59, .l(0, 70), .l(4, 59))
            box(.rose, -11, -76, 22, 16, 4)
            box(.slate, -11, -65, 22, 13, 2)
            box(.frost, -10, -65, 15, 13, 2)
            line(.ivory, 1.5, -11, -56, 9, -56)
        }
    }

    func access() {
        at(89, 97, -10) {
            box(.wood, -64, -72, 129, 152, 8)
            box(.ochre, -66, -77, 128, 152, 8)
            box(.milk, -56, -68, 109, 134, 3)
            box(.teal, -28, -72, 53, 17, 3)
            disc(.teal, -2, -73, 13); disc(.ivory, -2, -75, 6)
            for i in 0...2 {
                let y = CGFloat(i * 29 - 41)
                box(.teal, -45, y, 18, 18, 3)
                box(.ice, -42, y + 3, 12, 12, 1)
                if i < 2 { draw(.coral, 4, -42, y + 7, .l(-36, y + 13), .l(-24, y - 3)) }
                box(.ink, -15, y + 2, 51, 4, 2)
                box(.sky, -15, y + 11, 33, 3, 1)
            }
        }
        pencil(138, 90, 29, 1.03)
        at(148, 147) {
            disc(.ink, 0, 3, 40)
            disc(.denim, -1, -2, 40)
            ring(.sky, 2, 0, -2, 35)
            disc(.milk, 0, -21, 7)
            draw(.milk, 6, -20, -11, .q(0, -3, 20, -11))
            draw(.milk, 7, -11, 21, .l(0, 2), .l(12, 21))
            line(.milk, 9, 0, -8, 0, 4)
        }
        glint(156, 26, 9)
    }

    func message(
        _ x: CGFloat, _ y: CGFloat, _ scale: CGFloat, _ tone: Pigment, _ shadow: Pigment, _ left: Bool = false
    ) {
        at(x, y, 0, scale) {
            let sign: CGFloat = left ? -1 : 1
            cut(shadow, sign * 25, 23, .l(sign * 34, 47), .l(-sign * 8, 23))
            oval(shadow, 0, 0, 54, 34)
            oval(tone, 0, -4, 53, 33)
            for dx in [CGFloat(-19), 0, 19] { disc(.milk, dx, -3, 5) }
        }
    }

    func memory() {
        at(102, 107, 12) {
            box(.wood, -71, -62, 142, 123, 6)
            box(.sand, -71, -65, 142, 121, 6)
        }
        snapshot(90, 123, -11, 0.93)
        message(137, 69, 0.94, .jade, .teal)
        message(62, 49, 0.92, .coral, .brick, true)
        at(150, 146, 13) {
            cut(.coral, 0, 22, .c(-48, -15, -9, -27, 0, -5), .c(12, -30, 43, -12, 0, 22))
            draw(.rose, 2, -15, -4, .q(-16, -9, -10, -10))
        }
        glint(149, 19, 7)
    }

    func welcome() {
        message(67, 56, 1, .jade, .teal, true)
        message(138, 75, 0.93, .coral, .brick)
        box(.wood, 22, 145, 156, 37, 5)
        box(.ochre, 23, 147, 150, 30, 4)
        for x in [CGFloat(38), 162] {
            disc(.wood, x, 168, 3)
        }
        box(.ivory, 43, 156, 111, 16, 4)
        box(.teal, 63, 162, 71, 4, 2)
        box(.umber, 11, 135, 178, 14, 5)
        box(.sand, 11, 134, 177, 8, 3)
        at(95, 127) {
            line(.ink, 6, 0, -31, 0, -48)
            oval(.teal, 0, -45, 12, 4)
            cut(.ochre, -41, 0, .c(-42, -51, 42, -51, 42, 0))
            cut(.sun, -42, 0, .c(-42, -44, 26, -58, 29, 0))
            draw(.milk, 4, -31, -11, .q(-28, -24, -15, -27))
            box(.ink, -47, -2, 94, 11, 5)
            box(.teal, -44, -5, 88, 6, 3)
        }
        glint(52, 99, 11)
        glint(148, 26, 9, .sun)
    }

    func stadium() {
        disc(.sky, 99, 92, 80)
        disc(.ivory, 75, 44, 24)
        puff(131, 54, 1)
        summit(134, 37, 0.88, .teal, .jade)
        summit(70, 27, 1.04, .denim, .sea)
        oval(.ice, 99, 166, 85, 15)
        cut(.night, 13, 111, .l(187, 111), .l(166, 162), .q(100, 189, 35, 162))
        cut(.teal, 13, 111, .l(175, 111), .l(150, 165), .q(86, 183, 34, 161))
        for i in -4...4 {
            let start = CGFloat(100 + i * 18), end = CGFloat(100 + i * 14)
            line(.ice, 5, start, 117, end, CGFloat(169 - abs(i * 2)))
            box(.ink, end + 2, 147, 8, 17, 2)
            line(.sun, 2, end + 5, 150, end + 5, 158)
        }
        oval(.denim, 100, 115, 88, 26)
        oval(.milk, 100, 109, 88, 26)
        oval(.ink, 100, 108, 65, 17)
        oval(.sky, 100, 111, 55, 12)
        oval(.ice, 100, 114, 46, 9)
        for (dx, dy) in [(24, 59), (166, 74), (55, 26)] {
            let x = CGFloat(dx), y = CGFloat(dy)
            line(.ink, 2, x, y, x, dx == 55 ? 92 : 110)
            cut(.coral, x, y, .l(x + 22, y + 7), .l(x, y + 12))
        }
        glint(147, 31, 9, .sun)
    }
}
