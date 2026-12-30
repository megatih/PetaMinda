import CoreGraphics

extension PaperStudio {

    func note(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ scale: CGFloat, _ tone: Pigment) {
        at(x, y, angle, scale) {
            oval(tone, -4, 0, 10, 7)
            box(tone, 2, -31, 4, 31, 2)
            cut(tone, 4, -31, .q(18, -26, 18, -14), .q(12, -20, 4, -17))
        }
    }

    func practice() {
        disc(.teal, 99, 104, 80)
        disc(.jade, 92, 97, 72)
        at(91, 102, 18) {
            draw(
                .ochre, 23, -54, -55, .c(-42, -86, -6, -88, -4, -52), .l(0, 42),
                .c(1, 89, 64, 85, 51, 23), .l(38, -12))
            draw(
                .sun, 18, -54, -58, .c(-41, -88, -9, -86, -7, -52), .l(-4, 43),
                .c(-3, 85, 55, 80, 46, 20), .l(31, -12))
            draw(
                .ivory, 3, -54, -59, .c(-36, -92, -14, -80, -14, -57), .l(-11, 43),
                .q(-9, 74, 17, 75))
            draw(.ivory, 4, 30, -7, .l(42, 28))
            cut(.ink, -65, -34, .l(-48, -49), .l(-58, -62), .l(-73, -43))
            line(.night, 6, -74, -40, -70, -44)
            cut(.sun, 39, 8, .q(20, -11, 7, -14), .l(65, -39), .q(49, -21, 52, 7))
            at(35, -26, -21) {
                oval(.ochre, 0, 0, 35, 13)
                oval(.ivory, -1, -3, 34, 13)
                oval(.wood, -1, -4, 30, 10)
                oval(.umber, 1, -6, 25, 7)
            }
            for j in 0...5 {
                let y = CGFloat(15 * j - 41)
                line(.wood, 2.5, -10, y, 8, y + 3)
                disc(.ochre, 7, y + 2, 6)
                disc(.milk, 7, y + 1, 4)
            }
            line(.wood, 3, -4, -46, -2, 38)
            draw(.ochre, 2, -2, 38, .q(7, 47, 5, 61))
            disc(.ochre, 5, 54, 7)
            disc(.milk, 5, 54, 4)
        }
        note(44, 91, -12, 1.1, .coral)
        note(156, 42, 12, 0.92, .coral)
        glint(68, 52, 10, .ivory); glint(152, 140, 9); glint(35, 151, 8, .sun)
    }

    func boundaries() {
        disc(.night, 97, 98, 86)
        disc(.ink, 95, 95, 80)
        for (x, y) in [
            (21, 105), (51, 63), (32, 104), (74, 114), (36, 124), (131, 103), (159, 90), (82, 41), (87, 129),
        ] {
            disc(.ice, CGFloat(x), CGFloat(y), 1.2)
        }
        moon(133, 62, 83)
        puff(142, 95, 0.73, .ice); puff(60, 127, 1.09, .sky)
        glint(60, 29, 7, .sun); glint(141, 41, 8, .milk); glint(31, 79, 5, .ivory)
        handset(78, 108, -12, 1.07)
        at(75, 106, -12) {
            cut(
                .night, -19, 12, .q(-13, 8, -13, -4), .c(-13, -23, 13, -23, 13, -4),
                .q(13, 9, 19, 12))
            disc(.night, 0, -16, 4)
            line(.night, 2, -19, 13, 19, 13)
            arc(.night, 6, 0, 11, 7, 38, 141)
            line(.ivory, 7, -20, -21, 21, 21)
            line(.coral, 5, -20, -22, 21, 20)
        }
        sprig(136, 182, 19, 0.96)
    }

    func armchair(
        _ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ tone: Pigment, _ shadow: Pigment, _ cushion: Pigment
    ) {
        at(x, y, angle) {
            line(.wood, 7, -27, 28, -31, 51); line(.wood, 7, 27, 28, 31, 51)
            box(shadow, -34, -40, 71, 78, 16)
            box(tone, -36, -43, 68, 67, 16)
            box(shadow, -33, 7, 70, 31, 9)
            box(tone, -30, 4, 61, 20, 9)
            for dx in [CGFloat(-33), 30] {
                box(shadow, dx - 10, -5, 20, 40, 10)
                box(tone, dx - 11, -10, 18, 35, 9)
                disc(cushion, dx - 2, -1, 3)
            }
            at(0, -8, 11) {
                box(shadow, -15, -15, 33, 33, 5)
                box(cushion, -16, -18, 32, 34, 5)
                draw(.milk, 1.7, -12, -4, .l(0, -10), .l(12, -4))
                draw(.milk, 1.7, -12, 3, .l(0, -3), .l(12, 3))
            }
        }
    }

    func mentor() {
        oval(.sand, 101, 164, 86, 20)
        oval(.ochre, 101, 166, 66, 10)
        armchair(52, 125, -7, .coral, .brick, .sun)
        armchair(150, 120, 7, .teal, .pine, .jade)
        cut(.ochre, 66, 52, .l(72, 88), .l(103, 64))
        cut(.sun, 66, 54, .l(74, 83), .l(103, 61))
        box(.ochre, 49, 18, 98, 54, 26)
        box(.sun, 49, 14, 98, 54, 26)
        for dx in [CGFloat(78), 98, 118] { disc(.ivory, dx, 41, 6) }
        glint(166, 50, 9, .jade)
        glint(28, 39, 7, .sun)
    }

    func pivot() {
        disc(.sky, 101, 102, 80)
        puff(138, 98, 1)
        summit(80, 80, 0.97, .teal, .jade)
        cut(
            .olive, 14, 137, .q(47, 110, 102, 130), .q(161, 102, 188, 136), .q(175, 184, 100, 181),
            .q(39, 181, 14, 137))
        cut(
            .ivory, 45, 160, .q(67, 134, 92, 126), .q(74, 113, 41, 117), .q(67, 108, 105, 120),
            .q(126, 103, 158, 108), .q(135, 108, 113, 127), .q(83, 143, 83, 169))
        box(.wood, 83, 12, 18, 130, 3)
        box(.ochre, 83, 12, 8, 126, 3)
        at(90, 46, -8) {
            cut(.brick, -39, -12, .l(58, -12), .l(78, 0), .l(58, 18), .l(-39, 18))
            cut(.coral, -39, -16, .l(58, -16), .l(78, 0), .l(58, 14), .l(-39, 14))
            draw(.ivory, 4, 37, -1, .l(60, -1), .l(52, -8))
            line(.ivory, 4, 60, -1, 52, 6)
            disc(.wood, 0, 0, 3)
        }
        at(91, 79, 4) {
            cut(.teal, -76, 0, .l(-59, -15), .l(32, -15), .l(32, 16), .l(-56, 16))
            draw(.milk, 4, -38, 0, .l(-59, 0), .l(-51, -7))
            line(.milk, 4, -59, 0, -51, 7)
            disc(.pine, 0, 0, 3)
        }
        func boot(_ x: CGFloat, _ y: CGFloat, _ tone: Pigment) {
            at(x, y) {
                cut(tone, -16, -27, .l(13, -27), .l(17, -9), .q(46, -8, 43, 10), .l(-17, 10))
                box(.ink, -20, 8, 65, 8, 3)
                line(.umber, 6, -16, -26, 14, -26)
                for n in 0..<3 {
                    line(
                        .ivory, 2, 6 + CGFloat(n * 3), CGFloat(n * 6) - 20, 16 + CGFloat(n * 2),
                        CGFloat(n * 6) - 21)
                }
            }
        }
        boot(143, 154, .wood); boot(108, 171, .terracotta)
        sprig(42, 169, -9, 0.57)
    }
}
