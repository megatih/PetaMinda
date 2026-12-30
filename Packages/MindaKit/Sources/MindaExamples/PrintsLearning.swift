import CoreGraphics

extension PaperStudio {

    func voices() {
        at(100, 135, -6) {
            cut(
                .night, -79, -36, .q(-42, -52, 0, -34), .q(38, -53, 79, -36), .l(84, 32),
                .q(45, 24, 12, 43), .q(0, 54, -12, 43), .q(-40, 26, -84, 32))
            cut(
                .teal, -78, -37, .l(-75, -47), .l(75, -47), .l(79, -37), .l(81, 26),
                .q(43, 18, 0, 40), .q(-44, 17, -81, 26))
            cut(
                .sand, -73, -45, .q(-30, -61, 0, -42), .q(29, -59, 73, -45), .l(77, 21),
                .q(33, 13, 0, 36), .q(-42, 15, -77, 20))
            cut(.ivory, -72, -47, .q(-31, -63, 0, -45), .l(0, 32), .q(-30, 10, -76, 16))
            cut(.milk, 72, -47, .q(31, -63, 0, -45), .l(0, 32), .q(30, 10, 76, 16))
            for offset in [CGFloat(-15), -6, 3, 12] {
                draw(.ochre, 1.8, -62, offset, .q(-43, offset - 5, -13, offset + 4))
                draw(.jade, 1.8, 16, offset + 4, .q(41, offset - 5, 62, offset))
            }
            cut(.coral, 40, -39, .l(53, -42), .l(54, 42), .l(46, 36), .l(39, 44))
            draw(.sand, 2, 0, -39, .l(0, 28))
        }
        at(135, 73, 5) {
            cut(.brick, -22, 18, .l(-1, 15), .l(-25, 49))
            oval(.brick, 0, 0, 52, 39)
            oval(.coral, -1, -4, 51, 37)
            draw(.milk, 4, -24, -7, .q(-18, -20, -8, -6), .q(2, 6, 10, -7), .q(17, -19, 25, -6))
        }
        at(71, 56, -9) {
            cut(.pine, -14, 32, .l(6, 28), .l(17, 61))
            oval(.pine, 0, 0, 57, 40)
            oval(.jade, 0, -4, 56, 39)
            draw(.frost, 2, -46, -15, .q(-40, -30, -18, -34))
            for x in [-22, 0, 22] { disc(.ivory, CGFloat(x), -3, 6) }
        }
        glint(158, 17, 8)
        glint(23, 86, 7)
    }

    func eclipse() {
        disc(.ink, 96, 97, 86)
        disc(.denim, 94, 92, 81)
        for (x, y) in [
            (33, 84), (89, 23), (147, 48), (38, 133), (61, 158), (107, 144), (68, 43), (148, 69), (31, 116),
        ] {
            disc(.ice, CGFloat(x), CGFloat(y), 1.6)
        }
        glint(156, 82, 7, .ivory)
        glint(47, 54, 6)
        glint(86, 153, 6, .milk)
        at(88, 84) {
            for i in 0..<27 {
                at(0, 0, CGFloat(i) * 360 / 27) {
                    let tip = CGFloat(51 + (i * 23 % 17))
                    cut(i % 3 == 0 ? .sun : .ivory, -6, -38, .q(-5, -49, 4, -tip), .q(0, -48, 7, -39))
                }
            }
            disc(.sun, 0, 0, 50)
            disc(.ivory, 0, 0, 48)
            disc(.milk, 0, 0, 45)
            disc(.night, -1, 0, 41)
            glint(-36, 25, 13, .milk)
        }
        at(143, 140, -22) {
            disc(.milk, 0, 0, 47)
            disc(.sky, 0, 0, 45)
            cropOval(0, 0, 45, 45) {
                cut(
                    .teal, -47, -31, .q(8, -27, -4, -3), .l(-21, 0), .l(-17, 16), .q(-25, 26, -21, 42), .l(-44, 36)
                )
                cut(
                    .olive, -45, -19, .l(-22, -31), .l(0, -24), .l(-17, -16), .l(-34, -16), .l(-21, -9),
                    .l(-38, -3))
                cut(
                    .jade, 7, -3, .l(13, -14), .l(29, -16), .l(38, -38), .l(50, -4), .l(45, 32), .l(19, 42),
                    .l(29, 18), .l(23, 10), .l(11, 9))
                puff(-8, 14, 0.54)
                puff(16, -29, 0.46)
                fade(0.46) { cut(.night, -1, -45, .q(44, 0, -12, 48), .l(50, 48), .l(50, -45)) }
            }
        }
    }

    func snapshot(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ scale: CGFloat = 1) {
        at(x, y, angle, scale) {
            box(.ochre, -73, -61, 146, 125, 4)
            box(.ivory, -73, -65, 146, 126, 4)
            box(.milk, -72, -64, 143, 123, 4)
            box(.sky, -63, -55, 126, 95)
            disc(.sun, 30, -30, 17)
            puff(-31, -29, 0.88)
            summit(25, -20, 0.62, .teal, .jade)
            summit(-10, -24, 0.85)
            cut(.teal, -63, 24, .q(-30, 9, -6, 21), .q(21, 39, 63, 20), .l(63, 40), .l(-63, 40))
            cut(.jade, -63, 36, .q(-35, 28, 5, 34), .q(26, 20, 63, 27), .l(63, 40), .l(-63, 40))
            gull(5, -41, -10)
        }
    }

    func loupe(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat = 0, _ scale: CGFloat = 1) {
        at(x, y, angle, scale) {
            line(.ochre, 16, 30, 32, 49, 52)
            line(.brick, 25, 47, 50, 84, 89)
            line(.coral, 23, 47, 49, 85, 87)
            line(.rose, 4, 54, 48, 86, 81)
            line(.sun, 10, 41, 52, 51, 42)
            ring(.night, 12, 1, 3, 44)
            ring(.sun, 11, 0, 0, 44)
            ring(.ink, 6, 0, 0, 44)
            arc(.sky, 2, 0, 0, 44, 205, 279)
            fade(0.25) { disc(.ice, 0, 0, 39) }
            fade(0.83) {
                arc(.milk, 4, 0, 0, 34, 202, 256); arc(.milk, 2, 0, 0, 35, 67, 84)
            }
        }
    }

    func evidence() {
        at(101, 86, 9) {
            box(.coral, -69, -60, 133, 122, 5); box(.sun, -60, -51, 116, 105, 4)
        }
        snapshot(89, 94, -12)
        loupe(94, 84, 2, 0.98)
        glint(175, 54, 9)
        glint(29, 24, 7, .jade)
    }

    func visitors() {
        at(75, 130, -24) {
            draw(.green, 8, 0, 57, .q(6, 22, 0, 0))
            leaf(1, 51, -69, 55, .olive)
            leaf(3, 37, 67, 71, .teal)
            for i in 0..<11 {
                at(0, 0, CGFloat(i) * 360 / 11) {
                    oval(.terracotta, 0, -33, 13, 21)
                    oval(.coral, -1, -35, 13, 22)
                    draw(.rose, 2, -8, -39, .q(-8, -48, -1, -51))
                }
            }
            disc(.umber, 0, 0, 26)
            disc(.ochre, 0, -2, 24)
            disc(.sun, -2, -5, 21)
            for i in 0..<19 {
                at(0, 0, CGFloat(i) * 137) {
                    oval(.wood, 0, CGFloat(i + 2), 1.7, 2)
                }
            }
        }
        draw(.ochre, 2, 98, 72, .q(85, 47, 59, 53), .q(36, 64, 47, 71), .q(64, 79, 65, 60), .q(64, 35, 32, 40))
        glint(32, 33, 9, .sun)
        at(139, 73, -23) {
            at(0, -14, 43) {
                oval(.sea, 0, -19, 15, 26); oval(.frost, -1, -20, 14, 25)
                line(.milk, 2, 1, 1, -6, -30)
            }
            at(-3, -12, -19) {
                oval(.teal, 0, -22, 16, 28); oval(.ice, 0, -23, 15, 27)
                line(.sky, 1.7, 0, -2, -4, -36)
                line(.sky, 1.7, -2, -17, 9, -31)
            }
            cut(.night, 34, -5, .l(51, -1), .l(37, 6))
            oval(.night, 6, 0, 37, 25)
            cropOval(6, 0, 37, 25) {
                for i in 0...2 {
                    let x = CGFloat(i * 22) - 21
                    draw(.sun, 12, x, -29, .q(x + 15, -3, x - 2, 29))
                }
                fade(0.24) { oval(.umber, 8, 23, 35, 14) }
            }
            draw(.night, 3, -37, -3, .q(-50, -32, -59, -20))
            draw(.night, 3, -36, -6, .q(-32, -34, -47, -35))
            disc(.ink, -29, -2, 20)
            disc(.milk, -36, -7, 6); disc(.night, -38, -7, 3)
            line(.night, 3, -10, 16, -19, 29); line(.ink, 3, 6, 20, 4, 31)
            line(.ink, 3, 18, 15, 25, 28)
        }
        glint(163, 122, 8)
        glint(175, 111, 4, .jade)
    }
}
