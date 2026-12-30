import CoreGraphics

extension PaperStudio {

    func carrot(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ scale: CGFloat = 1) {
        at(x, y, angle, scale) {
            leaf(0, -3, -25, 38, .olive)
            leaf(0, -3, 2, 43, .green)
            leaf(0, -1, 29, 40, .leaf)
            cut(.flame, -17, 9, .c(-21, -14, 22, -14, 17, 12), .q(12, 55, 2, 74), .q(-10, 50, -17, 9))
            cut(.terracotta, 7, -4, .q(24, 1, 12, 33), .l(3, 67), .q(11, 14, 7, -4))
            draw(.sand, 2, -11, 10, .q(-7, 8, -3, 9))
            line(.ivory, 1.5, -7, 25, -2, 24)
            line(.wood, 1.5, 7, 18, 12, 18)
            line(.coral, 2, 1, 40, 8, 38)
        }
    }

    func apple(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat = 0, _ scale: CGFloat = 1) {
        at(x, y, angle, scale) {
            draw(.umber, 3, 0, -10, .q(-4, -24, 2, -28))
            leaf(0, -20, 75, 26, .green)
            cut(
                .coral, 0, -17, .c(-27, -28, -32, 4, -18, 18), .q(-10, 25, -1, 21),
                .c(26, 34, 37, -29, 0, -17))
            draw(.rose, 3, -17, -4, .q(-16, -12, -9, -12))
            draw(.brick, 2, -5, -13, .q(0, -9, 6, -14))
        }
    }

    func harvest() {
        box(.wood, 22, 82, 156, 54, 4)
        box(.umber, 27, 88, 146, 33, 3)
        leaf(74, 124, -11, 100, .olive)
        leaf(56, 126, -21, 110, .teal)
        leaf(62, 124, -37, 93, .jade)
        leaf(68, 125, 23, 83, .green)
        carrot(109, 61, 8)
        carrot(147, 74, 25, 0.99)
        apple(54, 98, -10)
        apple(90, 103, 8, 0.9)
        at(122, 108, -5) {
            disc(.teal, 0, 0, 26); leaf(-17, 19, 26, 46, .leaf); leaf(20, 12, -39, 45)
        }
        box(.umber, 26, 108, 148, 71, 4)
        for y in [CGFloat(104), 130, 154] {
            box(.ochre, 17, y, 166, 23, 3)
            box(.wood, 17, y + 16, 166, 7, 2)
            line(.sand, 1, 34, y + 3, 142, y + 3)
            draw(.wood, 1, 50, y + 12, .q(38, y + 8, 43, y + 9), .q(64, y + 7, 84, y + 11))
            line(.terracotta, 1.6, 97, y + 8, 144, y + 12)
        }
        for x in [CGFloat(21), 159] {
            box(.wood, x + 3, 102, 21, 79, 3)
            box(.sand, x, 102, 19, 78, 3)
            for y in [CGFloat(112), 141, 167] {
                disc(.umber, x + 10, y, 2.6)
                line(.ivory, 0.7, x + 9, y + 1, x + 11, y - 1)
            }
        }
        leaf(42, 101, 139, 42, .teal)
        leaf(153, 100, -104, 41, .green)
        glint(81, 26, 9)
    }

    func envelope(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat = 0, _ scale: CGFloat = 1) {
        at(x, y, angle, scale) {
            box(.ochre, -60, -35, 120, 77, 6)
            box(.sun, -60, -39, 120, 77, 6)
            cut(.ivory, -58, 36, .l(-12, -8), .q(0, -17, 14, -8), .l(58, 36))
            cut(.ochre, -60, -31, .l(-13, 13), .q(0, 21, 14, 13), .l(60, -31))
            cut(
                .milk, -59, -34, .l(-10, 6), .q(-2, 13, 10, 6), .l(59, -34), .q(56, -39, 48, -39),
                .l(-53, -39), .q(-58, -39, -59, -34))
            disc(.brick, 0, 8, 11)
            disc(.coral, 0, 5, 11)
            arc(.rose, 1.5, 0, 5, 7, 171, 287)
        }
    }

    func desk() {
        arc(.night, 12, 96, 95, 72, 170, 370)
        arc(.jade, 5, 96, 94, 72, 180, 354)
        arc(.teal, 21, 96, 94, 71, 212, 311)
        arc(.jade, 5, 96, 94, 78, 218, 289)
        for side in [-1, 1] {
            at(97 + CGFloat(69 * side), 105, CGFloat(-12 * side)) {
                box(.night, -16, -29, 33, 58, 15)
                box(.teal, -14, -25, 28, 48, 12)
                box(.ink, CGFloat(-12 * side) - 11, -32, 23, 65, 11)
                line(.sea, 4, CGFloat(-12 * side), -23, CGFloat(-12 * side), 18)
                box(.sun, CGFloat(12 * side) - 4, -12, 8, 24, 4)
            }
        }
        envelope(92, 137, -11, 1.04)
        draw(.night, 6, 171, 118, .q(192, 157, 140, 173))
        line(.night, 15, 126, 177, 145, 171)
        line(.jade, 4, 128, 174, 142, 170)
        draw(.coral, 8, 120, 90, .q(118, 65, 79, 70))
        cut(.coral, 87, 53, .l(86, 86), .l(64, 72))
        glint(28, 45, 8)
        glint(163, 35, 11)
    }

    func freight() {
        disc(.sun, 102, 92, 74)
        disc(.ivory, 110, 60, 26)
        puff(46, 62, 0.96)
        puff(153, 52, 0.84)
        gull(61, 36, -5); gull(82, 46, 16)
        box(.night, 33, 65, 18, 33, 3)
        box(.coral, 33, 71, 18, 8)
        box(.ivory, 26, 81, 44, 48, 2)
        box(.ink, 22, 77, 51, 6, 2)
        for i in 0..<4 { box(.teal, 30 + CGFloat(i * 10), 86, 7, 8, 1) }
        line(.night, 2, 56, 76, 56, 52)
        cut(.coral, 56, 53, .l(78, 57), .l(56, 63))
        func cargo(_ x: CGFloat, _ y: CGFloat, _ tone: Pigment) {
            box(.night, x, y, 30, 21, 1.8)
            box(tone, x + 0.4, y, 29, 20, 1.8)
            for idx in 0...4 {
                fade(0.36) { line(.night, 1.5, x + 4 + CGFloat(idx * 5), y + 3, x + 4 + CGFloat(idx * 5), y + 17) }
            }
        }
        at(76, 98) {
            cargo(0, 0, .teal); cargo(31, 0, .sun); cargo(62, 0, .sea)
            cargo(0, -21, .flame); cargo(31, -21, .denim)
            cargo(31, -42, .coral)
        }
        cut(.ink, 11, 115, .l(129, 115), .l(141, 103), .l(188, 103), .l(159, 156), .l(32, 156))
        cut(.night, 11, 115, .l(117, 128), .l(188, 103), .l(159, 156), .l(32, 156))
        cut(.coral, 21, 135, .q(120, 142, 176, 125), .l(157, 157), .l(32, 156))
        line(.sand, 1.5, 21, 119, 124, 119)
        disc(.milk, 157, 116, 6); disc(.teal, 157, 116, 3)
        for x in [CGFloat(40), 51, 62, 73] { disc(.ivory, x, 127, 2.5) }
        sailWater()
    }

    func walk() {
        oval(.wood, 99, 176, 68, 12)
        oval(.sand, 99, 171, 66, 10)
        box(.ink, 52, 146, 94, 24, 4)
        oval(.pine, 99, 149, 88, 18)
        oval(.jade, 99, 145, 88, 16)
        oval(.teal, 99, 146, 68, 12)
        oval(.ink, 99, 146, 49, 9)
        cut(
            .terracotta, 66, 34, .l(131, 34), .c(103, 79, 196, 67, 139, 142), .q(99, 154, 59, 142),
            .c(1, 71, 92, 76, 66, 34))
        cut(.wood, 108, 43, .l(129, 43), .c(112, 70, 192, 76, 139, 142), .l(108, 146), .q(143, 93, 118, 78))
        oval(.flame, 98, 36, 39, 11)
        oval(.sand, 98, 33, 39, 10)
        oval(.umber, 98, 33, 31, 6)
        draw(.ivory, 4, 61, 73, .q(96, 89, 136, 73))
        draw(.teal, 17, 47, 99, .q(101, 114, 152, 99))
        draw(
            .sun, 3, 47, 96, .l(58, 105), .l(74, 99), .l(90, 110), .l(108, 102), .l(125, 109), .l(137, 99),
            .l(151, 102))
        draw(.sand, 5, 53, 126, .q(97, 141, 146, 126))
        fade(0.58) { draw(.ivory, 5, 60, 88, .q(80, 63, 82, 54)) }
        draw(.teal, 2, 14, 114, .q(-5, 80, 33, 66))
        draw(.jade, 2, 21, 115, .q(5, 89, 29, 77))
        glint(161, 55, 12)
        glint(173, 74, 5, .jade)
        glint(42, 45, 6, .coral)
    }
}
