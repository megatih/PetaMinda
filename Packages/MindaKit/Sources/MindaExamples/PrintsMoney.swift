import CoreGraphics

extension PaperStudio {

    func gold() {
        disc(.teal, 97, 104, 80)
        disc(.jade, 97, 99, 73)
        line(.night, 9, 98, 36, 98, 128)
        line(.ivory, 3, 97, 37, 97, 131)
        box(.teal, 63, 118, 70, 14, 3)
        box(.ink, 59, 126, 78, 8, 4)
        at(98, 35, -8) {
            line(.night, 7, -58, 0, 58, 0)
            disc(.ochre, 0, 0, 12)
            disc(.sun, -1, -3, 10)
            disc(.ivory, -3, -6, 4)
        }
        func pan(_ x: CGFloat, _ y: CGFloat) {
            draw(.milk, 2, x - 28, y + 48, .l(x, y), .l(x + 28, y + 48))
            line(.ink, 2, x, y, x, y + 50)
            cut(.ochre, x - 31, y + 47, .q(x, y + 87, x + 31, y + 47))
            line(.sun, 6, x - 30, y + 47, x + 30, y + 47)
            disc(.coral, x, y, 6)
        }
        pan(40, 43); pan(156, 27)
        func bar(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ scale: CGFloat) {
            at(x, y, angle, scale) {
                cut(.ochre, -47, -11, .l(20, -11), .l(51, -4), .l(59, 24), .l(-53, 24))
                cut(.sun, -47, -11, .l(17, -11), .l(22, 23), .l(-54, 23))
                cut(.ivory, -47, -11, .l(-19, -25), .l(43, -25), .l(17, -11))
                cut(.sand, 43, -25, .l(55, 7), .l(22, 23), .l(17, -11))
                cut(.ivory, -16, -11, .l(-4, -11), .l(-34, 23), .l(-46, 23))
                line(.milk, 2, -43, -9, 16, -9)
            }
        }
        bar(131, 134, 8, 0.97)
        bar(69, 159, -9, 1.1)
        glint(38, 126, 13, .ivory); glint(169, 111, 8)
    }

    func house(_ x: CGFloat, _ y: CGFloat, _ roof: Pigment, _ scale: CGFloat = 1) {
        at(x, y, 0, scale) {
            box(.ochre, -34, -23, 67, 50)
            box(.ivory, -33, -24, 45, 51)
            cut(.sand, -33, -24, .l(-12, -47), .l(11, -24))
            box(.wood, 14, -52, 10, 19)
            cut(roof, -43, -18, .l(-17, -54), .l(12, -54), .l(42, -18), .l(10, -18), .l(-12, -41), .l(-30, -18))
            box(.teal, -25, -9, 21, 36, 3)
            disc(.sun, -10, 9, 2)
            box(.ink, 17, -6, 11, 19)
            box(.sky, 19, -4, 7, 13)
            line(.ivory, 1.5, 16, 2, 28, 2)
        }
    }

    func rent() {
        disc(.sky, 101, 98, 82)
        disc(.sun, 75, 51, 24)
        puff(127, 46, 1)
        oval(.leaf, 101, 133, 92, 26)
        house(57, 108, .coral, 1.12)
        house(148, 105, .ink)
        cut(.slate, 13, 148, .l(182, 136), .l(190, 163), .l(18, 182))
        for j in 0..<5 {
            let x = CGFloat(j * 33 + 25), y = CGFloat(164 - 3 * j)
            line(.milk, 3, x, y, x + 19, y - 2)
        }
        line(.ink, 7, 98, 67, 98, 161)
        box(.teal, 79, 151, 38, 11, 4)
        disc(.coral, 98, 72, 31)
        disc(.milk, 98, 72, 26)
        box(.denim, 83, 56, 30, 29, 6)
        box(.sky, 87, 61, 22, 12, 2)
        for x in [CGFloat(89), 107] {
            disc(.sun, x, 79, 3); box(.night, x - 2, 84, 5, 5, 1)
        }
        leaf(164, 145, 37, 38, .teal)
        leaf(166, 147, -35, 25, .green)
    }

    func coin(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
        at(x, y, 0, radius / 16) {
            disc(.ochre, 1, 2, 16)
            disc(.sun, 0, 0, 16)
            ring(.ivory, 1.6, 0, 0, 12)
            arc(.ochre, 1.6, 0, 0, 12, 5, 75)
            cut(.sand, -11, 1, .l(-2, -10), .l(6, -10), .l(-9, 6))
        }
    }

    func purse(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ tone: Pigment, _ deep: Pigment) {
        at(x, y, angle) {
            cut(deep, -28, -22, .l(28, -22), .c(50, 6, 61, 37, 4, 37), .q(-58, 39, -43, 7))
            cut(tone, -28, -28, .l(28, -28), .c(49, 4, 46, 30, 8, 30), .q(-54, 34, -43, 4))
            draw(deep, 3, -30, -21, .l(-37, 3))
            draw(deep, 3, 26, -20, .q(36, 2, 32, 8))
            draw(.ink, 7, -36, -15, .l(-26, -29), .l(26, -29), .l(35, -16))
            draw(.ivory, 3, -34, -17, .l(-26, -30), .l(26, -30), .l(33, -18))
            for dx in [CGFloat(-7), 7] { disc(.ochre, dx, -36, 8); disc(.sun, dx, -38, 7) }
            arc(.ivory, 1.5, 0, 0, 20, 16, 165)
            coin(0, -2, 13)
        }
    }

    func remit() {
        draw(.teal, 11, 29, 75, .q(43, 22, 114, 34))
        draw(.jade, 3, 26, 70, .q(42, 15, 112, 30))
        cut(.teal, 106, 13, .l(132, 37), .l(101, 50))
        draw(.ochre, 11, 168, 116, .q(140, 177, 76, 164))
        draw(.sun, 4, 164, 114, .q(137, 168, 78, 160))
        cut(.ochre, 84, 145, .l(52, 160), .l(77, 184))
        purse(56, 117, -12, .teal, .pine)
        purse(141, 80, 11, .coral, .brick)
        coin(77, 56, 13); coin(96, 136, 10)
        glint(169, 139, 10); glint(34, 52, 5, .coral)
    }

    func basket() {
        draw(.wood, 11, 36, 112, .c(42, -18, 157, -11, 166, 118))
        draw(.ochre, 5, 35, 111, .c(41, -21, 155, -9, 164, 117))
        leaf(58, 126, -23, 87, .teal); leaf(73, 124, -26, 90, .jade)
        at(93, 79, 6) {
            box(.sky, -20, -25, 40, 69, 2)
            cut(.ivory, -20, -25, .l(-13, -40), .l(17, -40), .l(20, -25))
            line(.night, 4, -12, -40, 14, -40)
            oval(.milk, 0, -3, 13, 18)
        }
        at(144, 75, 23) {
            box(.ochre, -16, -58, 33, 117, 16)
            box(.sand, -17, -57, 30, 109, 15)
            for j in 0...3 {
                let y = CGFloat(j * 19 - 38)
                draw(.ochre, 6, -8, y + 5, .q(0, y, 8, y - 5))
            }
        }
        apple(64, 93, -5); carrot(129, 93, 13, 0.82)
        cut(.wood, 15, 103, .l(185, 103), .l(162, 170), .q(98, 188, 38, 170))
        cut(.ochre, 15, 103, .l(178, 103), .l(154, 166), .q(98, 181, 39, 166))
        for n in -4...4 { line(.sand, 6, 100 + CGFloat(n * 17), 108, 100 + CGFloat(n * 13), 169) }
        for j in 0...2 {
            let y = CGFloat(j * 18 + 123)
            draw(.wood, 5, CGFloat(j * 5 + 25), y, .q(100, y + 14, CGFloat(175 - j * 5), y))
        }
        box(.wood, 13, 102, 174, 15, 7)
        box(.sand, 13, 99, 174, 11, 5)
        for x in [CGFloat(38), 163] { disc(.wood, x, 107, 8); disc(.sun, x, 105, 5) }
        glint(22, 54, 8)
    }
}
