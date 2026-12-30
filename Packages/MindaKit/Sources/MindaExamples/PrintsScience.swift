import CoreGraphics

extension PaperStudio {

    func cosmos() {
        disc(.night, 96, 95, 87)
        disc(.ink, 92, 87, 79)
        for (x, y) in [
            (42, 52), (62, 64), (91, 26), (139, 43), (46, 135), (123, 95), (78, 123), (155, 69), (70, 149),
        ] {
            disc(.ivory, CGFloat(x), CGFloat(y), 1.6)
        }
        at(89, 81, -27) {
            for i in 0..<2 {
                at(0, 0, CGFloat(i * 180)) {
                    cut(
                        .iris, -9, 1, .c(-76, -8, -26, -50, 42, -31), .c(83, -16, 83, 29, 27, 42),
                        .c(82, 4, 41, -28, 5, -12), .q(-13, -7, -9, 1))
                    draw(.lilac, 5, -11, 2, .c(-75, -23, -10, -41, 35, -26), .q(58, -20, 63, 2))
                    draw(.rose, 2, 9, -18, .q(34, -24, 46, -14))
                    draw(.lilac, 1, -7, -38, .q(31, -43, 57, -24))
                    for j in 0..<21 {
                        let angle = CGFloat(j) * 0.115 - 2.1
                        disc(
                            j % 3 == 0 ? .sand : .milk, cos(angle) * 57, sin(angle) * 29, CGFloat(j % 3 + 1) * 0.58
                        )
                    }
                }
            }
            oval(.coral, 0, 0, 23, 13)
            oval(.sun, 0, 0, 20, 10)
            oval(.ivory, 0, 0, 16, 8)
            glint(0, 0, 18, .milk)
        }
        glint(58, 37, 6, .milk); glint(151, 54, 8, .sun); glint(34, 112, 9, .lilac)
        at(135, 142, -30) {
            line(.night, 7, -60, 0, 61, 0)
            for col in [-57, 26] {
                let x = CGFloat(col)
                box(.ice, x, -18, 31, 36, 2)
                for i in 0..<3 {
                    for j in 0..<4 {
                        box(.denim, x + 2 + CGFloat(i * 9), -16 + CGFloat(j * 8), 8, 7, 0.7)
                    }
                }
            }
            box(.ochre, -24, -17, 48, 40, 4)
            box(.sun, -23, -21, 46, 38, 4)
            oval(.ochre, 0, 17, 23, 5)
            box(.ice, -17, -35, 34, 35)
            oval(.ink, 0, -35, 17, 7)
            oval(.night, 0, -35, 12, 4)
            line(.milk, 6, -11, -26, -11, -6)
            box(.ochre, -17, -10, 34, 5)
            line(.night, 4, 0, 17, 0, 35)
            oval(.ivory, 0, 32, 17, 5)
            cut(.sand, -17, 32, .q(-2, 56, 17, 32), .q(1, 40, -17, 32))
        }
    }

    func ice() {
        disc(.sky, 99, 95, 85)
        disc(.ivory, 115, 43, 23)
        puff(58, 43, 0.9)
        puff(146, 62, 1, .ice)
        summit(120, 29, 1.05)
        summit(73, 46, 1.06, .teal, .jade)
        cut(.sea, 15, 113, .l(68, 91), .l(108, 111), .l(171, 81), .l(185, 105), .l(167, 157), .l(57, 159))
        cut(.night, 15, 113, .l(36, 94), .l(98, 142), .l(180, 96), .l(169, 139), .l(115, 169), .l(61, 145))
        cut(.sky, 45, 148, .q(103, 119, 92, 80), .l(140, 82), .q(104, 115, 156, 156), .l(76, 175))
        cut(
            .ice, 48, 134, .l(64, 117), .l(82, 110), .l(78, 103), .l(90, 93), .l(91, 79),
            .q(117, 88, 140, 82), .l(128, 91), .l(121, 105), .l(131, 118), .l(125, 119), .l(149, 132),
            .l(140, 143), .l(123, 134), .l(118, 141), .l(97, 137), .l(88, 145), .l(74, 140), .l(60, 141))
        cut(
            .milk, 48, 134, .l(64, 117), .l(82, 110), .l(78, 103), .l(90, 93), .l(91, 79),
            .l(112, 86), .q(82, 110, 106, 118), .l(89, 115), .l(79, 122), .l(102, 126), .l(83, 135), .l(71, 131))
        cut(.denim, 62, 140, .l(70, 141), .l(65, 159))
        cut(.sea, 98, 138, .l(115, 141), .l(104, 168))
        cut(.jade, 131, 139, .l(140, 143), .l(147, 165))
        draw(.sky, 2, 88, 99, .l(93, 103), .l(99, 101))
        draw(.ice, 3, 88, 146, .l(82, 161))
        sailWater(100, 162, 0.96)
        cut(.milk, 61, 166, .l(75, 155), .l(87, 166))
        cut(.ice, 130, 171, .l(133, 163), .l(152, 171))
        gull(44, 62); gull(61, 70, 17)
    }

    func shells() {
        disc(.teal, 101, 99, 84)
        disc(.jade, 101, 95, 79)
        at(52, 146, -18) {
            for j in 0..<3 {
                at(0, 0, CGFloat(27 * j - 28), CGFloat(7 + j) / 10) {
                    cut(.olive, 0, 0, .c(-34, -26, 18, -69, -4, -86), .c(41, -60, -1, -23, 4, 0))
                    draw(.lime, 2, 1, -5, .q(-6, -31, 5, -52))
                }
            }
        }
        oval(.sand, 105, 163, 76, 18)
        oval(.ivory, 95, 158, 69, 16)
        at(115, 160, 16) {
            cut(.brick, -29, 11, .l(-25, -20), .l(28, -20), .l(35, 11))
            for n in -4...4 {
                at(0, 0, CGFloat(n * 14), 1 - CGFloat(abs(n)) * 0.057) {
                    cut(.brick, -1, 1, .l(-17, -83), .c(-22, -122, 24, -119, 18, -86), .l(4, 4))
                    cut(
                        n % 2 == 0 ? .coral : .rose, -1, 0, .l(-17, -90),
                        .c(-17, -116, 18, -116, 17, -90), .l(2, 0))
                    draw(.sand, 2, 0, -8, .l(-8, -85), .q(-10, -102, 0, -102))
                    fade(0.5) { line(.ivory, 2, 2, -43, 6, -91) }
                }
            }
            oval(.sun, 0, -2, 11, 6)
        }
        for (x, y, r) in [(138, 28, 16), (93, 34, 8), (165, 60, 10)] {
            fade(0.55) { disc(.ice, CGFloat(x), CGFloat(y), CGFloat(r)) }
            ring(.ice, 2, CGFloat(x), CGFloat(y), CGFloat(r))
            arc(.milk, 2, CGFloat(x), CGFloat(y), CGFloat(r - 4), 205, 268)
        }
        glint(63, 63, 7, .milk); glint(33, 155, 7, .ivory)
        disc(.ochre, 61, 162, 3); disc(.terracotta, 54, 167, 2)
    }

    func cooling() {
        disc(.sky, 101, 101, 84)
        puff(132, 52, 1.17)
        puff(152, 71, 0.72, .ice)
        at(56, 48) {
            for n in 0..<12 { at(0, 0, CGFloat(n * 30)) { line(.ochre, 4, 0, -29, 0, -39) } }
            disc(.sun, 0, 0, 26)
            arc(.ivory, 3, 0, 0, 21, 195, 253)
        }
        sprig(51, 165, -20, 0.98)
        box(.ochre, 39, 120, 128, 56)
        cut(.ivory, 43, 124, .l(78, 82), .l(115, 127), .l(115, 176), .l(43, 176))
        box(.teal, 66, 135, 26, 41, 3)
        disc(.sun, 85, 157, 2)
        for x in [CGFloat(123), 145] {
            box(.night, x, 136, 15, 24); box(.sky, x + 2, 138, 10, 18); line(.sand, 2, x, 146, x + 16, 146)
        }
        cut(.coral, 20, 131, .l(72, 75), .l(83, 75), .l(130, 131), .l(115, 131), .l(77, 92), .l(35, 131))
        cut(.milk, 76, 75, .l(139, 75), .l(186, 131), .l(127, 131))
        for j in 0..<4 {
            let y = CGFloat(81 + j * 13), x = CGFloat(83 + j * 12)
            draw(.sand, 2, x, y, .q(36 + x, y + 2, x + 59, y))
        }
        for x in [CGFloat(90), 105, 120, 135] { line(.sand, 1.4, x, 78, x + 44, 129) }
        draw(.flame, 6, 75, 59, .l(120, 95), .l(165, 25))
        cut(.flame, 147, 24, .l(174, 13), .l(171, 41))
        line(.milk, 2, 124, 86, 162, 27)
        leaf(147, 176, 43, 42, .teal)
        leaf(151, 178, -19, 28, .green)
    }
}
