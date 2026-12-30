import CoreGraphics

extension PaperStudio {

    func game() {
        disc(.sky, 95, 95, 76)
        puff(43, 90, 1.09); puff(155, 70, 1, .ice)
        cut(.wood, 35, 115, .l(151, 111), .l(141, 132), .l(123, 144), .l(89, 174), .l(68, 152), .l(59, 130))
        cut(.terracotta, 42, 115, .l(89, 118), .l(86, 169), .l(62, 144), .l(59, 131))
        cut(.umber, 99, 116, .l(151, 116), .l(110, 154), .l(122, 134))
        oval(.green, 96, 112, 71, 20)
        oval(.leaf, 96, 107, 71, 19)
        cut(.ivory, 49, 124, .q(111, 110, 83, 101), .l(98, 100), .q(119, 107, 80, 126))
        tree(136, 105, 0.43)
        box(.ochre, 58, 65, 64, 41)
        cut(.ivory, 57, 106, .l(57, 64), .l(83, 38), .l(108, 67), .l(108, 106))
        cut(.coral, 42, 72, .l(81, 27), .l(110, 27), .l(139, 71), .l(111, 71), .l(81, 44), .l(55, 72))
        draw(.brick, 3, 49, 71, .l(82, 37), .l(113, 71), .l(137, 71))
        box(.teal, 73, 78, 24, 28, 4)
        line(.ink, 4, 78, 85, 91, 85)
        disc(.sun, 90, 95, 2)
        envelope(83, 63, 0, 0.24)
        line(.ink, 2, 119, 49, 119, 14)
        cut(.sun, 119, 14, .l(144, 20), .l(119, 26))
        envelope(156, 149, -13, 0.46)
        draw(.jade, 2, 37, 109, .c(-6, 103, 30, 65, 49, 94))
        puff(37, 161, 0.92, .ice); puff(79, 184, 0.77)
        glint(159, 36, 8, .sun); glint(23, 123, 7, .jade)
    }

    func stall(_ x: CGFloat, _ y: CGFloat, _ scale: CGFloat = 1) {
        at(x, y, 0, scale) {
            box(.wood, -64, -42, 128, 122, 2)
            box(.umber, -55, -16, 110, 93)
            box(.ochre, -65, 32, 130, 48)
            for n in -4...4 {
                line(.wood, 1.5, CGFloat(n * 14), 35, CGFloat(n * 14), 76)
            }
            for i in -3...3 {
                let tone: Pigment = i % 2 == 0 ? .ivory : .coral
                let ax = CGFloat(i * 21)
                cut(
                    tone, ax - 11, -12, .l(ax + 10, -12), .l(CGFloat(17 * i + 9), -56),
                    .l(CGFloat(17 * i - 9), -56))
                cut(
                    i % 2 == 0 ? .sand : .brick, ax - 11, -14, .l(ax + 10, -14), .l(ax + 10, -7),
                    .q(ax, 13, ax - 11, -7))
            }
            box(.terracotta, -61, -60, 122, 6, 3)
            apple(-34, 20, 13, 0.61); apple(-13, 24, -14, 0.54)
            box(.sand, -70, 31, 140, 10, 3)
        }
    }

    func sound() {
        stall(84, 87, 0.99)
        at(136, 126, 16) {
            for sign in [-1, 1] {
                let side = CGFloat(sign)
                at(13 * side, -41, 32 * side) {
                    box(.ink, -10, -28, 20, 31, 8)
                    box(.teal, -9, -26, 16, 18, 5)
                    for i in 0...3 {
                        line(.ice, 1.4, -5, CGFloat(i * 4 - 23), 4, CGFloat(i * 4 - 23))
                    }
                }
            }
            box(.night, -36, -45, 74, 102, 9)
            box(.slate, -37, -46, 70, 98, 9)
            box(.night, -32, -40, 60, 31, 4)
            box(.frost, -28, -37, 52, 24, 2)
            for i in 0..<15 {
                let x = CGFloat(i * 3 - 23), r = CGFloat((i * 17) % 9)
                line(.teal, 1.6, x, -25 - r, x, -25 + r)
            }
            disc(.ink, -2, 21, 22); ring(.sky, 2, -2, 21, 17)
            disc(.coral, -2, 21, 12)
            disc(.sun, -5, 17, 3)
        }
        note(161, 45, 11, 1, .jade); note(37, 91, -6, 0.74, .sun)
        glint(141, 21, 8)
    }

    func mural() {
        for j in 0..<6 {
            for i in 0..<3 {
                let x = CGFloat(14 + (j % 2) * 21 + 50 * i), y = CGFloat(j * 21 + 43)
                box(j % 2 == 0 ? .wood : .brick, x, y, 48, 19, 3)
                box((i + j) % 3 == 1 ? .terracotta : .flame, x, y, 47, 16, 3)
            }
        }
        cut(
            .jade, 32, 142, .q(24, 88, 111, 79), .q(133, 79, 151, 64), .l(171, 95),
            .q(129, 124, 88, 116), .l(78, 134), .l(80, 117), .q(48, 121, 32, 142))
        cut(
            .teal, 32, 142, .q(24, 88, 111, 79), .q(133, 79, 151, 64), .l(156, 72),
            .q(136, 88, 109, 87), .q(55, 90, 32, 142))
        draw(.ivory, 2, 42, 122, .q(61, 99, 99, 99))
        draw(.sky, 3, 45, 98, .q(51, 91, 71, 84))
        line(.teal, 5, 126, 98, 126, 140)
        disc(.teal, 126, 151, 4)
        at(125, 67, 37) {
            cut(.ink, -20, -8, .l(-5, -18), .l(-7, -46), .c(-10, -66, 10, -66, 7, -46), .l(6, -18), .l(23, -9))
            disc(.ivory, 0, -50, 3)
            box(.sand, -23, 3, 46, 37, 3)
            for j in 0..<6 { line(.ochre, 1.3, CGFloat(6 * j - 18), 10, CGFloat(6 * j - 18), 34) }
            cut(.teal, -23, 42, .l(-23, 28), .q(-9, 19, 0, 25), .q(11, 30, 23, 23), .l(23, 42))
            line(.jade, 2, -20, 38, 21, 38)
            box(.slate, -24, -11, 48, 20, 2)
            box(.sky, -24, -9, 48, 14, 2)
            line(.ice, 3, -16, -7, -14, 2)
            disc(.night, -9, -2, 2); disc(.ink, 10, -2, 2)
        }
        glint(66, 26, 10)
    }

    func stage() {
        box(.night, 20, 26, 160, 139, 8)
        box(.plum, 30, 31, 140, 114)
        box(.wood, 15, 144, 170, 21, 5)
        box(.ochre, 10, 162, 180, 15, 3)
        oval(.sun, 100, 146, 59, 13)
        oval(.ivory, 100, 145, 44, 9)
        fade(0.4) {
            cut(.sun, 92, 34, .l(108, 34), .l(157, 145), .l(43, 145))
        }
        for sign in [-1, 1] {
            at(100, 80) {
                let s = CGFloat(sign)
                cut(
                    .brick, s * 14, -55, .q(s * 18, -3, s * 56, 23), .q(s * 35, 60, s * 34, 72),
                    .q(s * 61, 80, s * 85, 69), .l(s * 85, -55))
                cut(
                    .coral, s * 23, -55, .q(s * 31, 4, s * 61, 23), .l(s * 49, 68),
                    .q(s * 69, 77, s * 83, 64), .l(s * 83, -55))
                draw(.brick, 5, s * 53, -43, .q(s * 57, 0, s * 69, 20), .l(s * 64, 65))
                draw(.rose, 2, s * 64, -37, .l(s * 75, 22))
                line(.sun, 7, s * 55, 23, s * 85, 23)
                line(.ivory, 2, s * 56, 22, s * 81, 22)
            }
        }
        for i in 0...2 {
            let x = CGFloat(38 + i * 61)
            oval(.ochre, x, 34, 31, 19)
            oval(.brick, x, 31, 31, 19)
        }
        box(.sun, 10, 13, 180, 12, 5)
        for i in 0..<11 { disc(.milk, CGFloat(i * 16 + 20), 19, 3) }
        glint(102, 86, 15, .ivory); glint(83, 104, 7); glint(117, 70, 6)
    }
}
