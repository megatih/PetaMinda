import CoreGraphics

extension PaperStudio {

    func supper() {
        func plate(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ rim: Pigment, _ food: () -> Void) {
            at(x, y, 0, radius / 50) {
                disc(.ink, 0, 3, 50); disc(rim, 0, 0, 50)
                disc(.milk, 0, 0, 44); disc(.sand, 0, 0, 39); disc(.ivory, 0, 1, 37)
                food()
            }
        }
        plate(65, 64, 51, .jade) {
            disc(.ochre, 0, 0, 36)
            disc(.flame, 0, 1, 34)
            draw(.milk, 3, -15, 21, .c(43, 18, 24, -36, -5, -24), .q(-38, -11, -14, 5))
            leaf(1, 0, 48, 22, .green); leaf(1, 0, -46, 19, .teal)
            for n in 0...5 { at(0, 0, CGFloat(n * 60)) { disc(.sun, 0, 28, 3) } }
        }
        plate(143, 83, 43, .coral) {
            for n in 0...6 {
                at(0, 0, CGFloat(n * 53)) {
                    leaf(3, -3, 0, 32, n % 2 == 0 ? .leaf : .jade)
                    disc(.coral, 10, -24, 6)
                }
            }
            disc(.ivory, 0, 0, 8)
        }
        plate(95, 142, 48, .teal) {
            for n in 0...8 {
                at(0, 0, CGFloat(n * 40)) {
                    oval(.ochre, 0, -19, 9, 16)
                    oval(.sand, -2, -21, 6, 12)
                }
            }
            disc(.teal, 0, 0, 14)
            disc(.brick, 0, 0, 10)
            disc(.flame, -2, -3, 5)
        }
        at(67, 109, 44) {
            leaf(0, 0, -23, 82, .teal)
            leaf(2, 3, 23, 86, .green)
            leaf(-1, 0, 4, 86, .leaf)
            box(.green, -9, -21, 18, 46, 9)
            box(.milk, -10, 7, 20, 58, 10)
            line(.sand, 1.2, -5, 17, -5, 58)
            for dx in [CGFloat(-4), 2, 5] { line(.ochre, 1.5, dx, 63, dx + 2, 69) }
        }
        glint(130, 20, 8)
    }

    func wardrobe() {
        func jacket(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ tone: Pigment, _ deep: Pigment) {
            at(x, y, angle) {
                draw(.ink, 4, 0, -47, .l(0, -56), .c(0, -62, 13, -58, 10, -70), .q(3, -82, -7, -71))
                draw(.ochre, 6, -43, -14, .l(0, -48), .l(43, -14))
                line(.wood, 4, -43, -14, 43, -14)
                cut(
                    deep, -21, -40, .l(21, -40), .l(42, -24), .l(54, 45), .l(33, 49), .l(32, 65),
                    .l(-33, 65), .l(-35, 48), .l(-54, 42), .l(-42, -24))
                cut(
                    tone, -20, -38, .l(0, -24), .l(20, -40), .l(38, -21), .l(48, 39), .l(34, 43), .l(27, 9),
                    .l(28, 61), .l(-31, 61), .l(-28, 4), .l(-37, 41), .l(-54, 37), .l(-42, -21))
                cut(.ivory, -18, -40, .l(0, -29), .l(19, -40), .l(13, -18), .l(0, 0), .l(-16, -23))
                cut(deep, -19, -40, .l(0, -1), .l(-17, -11), .l(-11, -15), .l(-26, -23))
                cut(deep, 19, -40, .l(0, -1), .l(17, -11), .l(11, -15), .l(26, -23))
                line(deep, 2, 0, 0, 0, 60)
                line(deep, 3, -23, 39, -12, 31)
                line(deep, 3, 24, 39, 12, 31)
                for i in 0...3 { disc(.sun, 4, CGFloat(i * 12 + 10), 2.5) }
            }
        }
        jacket(66, 93, -7, .teal, .pine)
        jacket(131, 118, 10, .coral, .brick)
        glint(149, 27, 10); glint(45, 177, 9, .jade)
    }

    func watch() {
        draw(.ink, 5, 72, 13, .l(101, 39), .l(134, 9))
        for x in [CGFloat(49), 148] { box(.ink, x, 132, 13, 24, 6) }
        box(.night, 18, 34, 164, 110, 14)
        box(.teal, 16, 31, 160, 105, 13)
        box(.ink, 23, 37, 147, 85, 9)
        box(.leaf, 27, 42, 139, 74, 8)
        for x in [CGFloat(48), 88, 128] {
            box(.olive, x, 42, 20, 74)
        }
        ring(.milk, 2, 98, 78, 20); line(.milk, 2, 98, 43, 98, 114)
        for x in [CGFloat(35), 143] {
            box(.ivory, x, 53, 17, 51)
            box(.leaf, x + 2, 55, 13, 47)
        }
        football(142, 91, 8)
        football(117, 143, 42)
        at(50, 143, -11) {
            for i in -2...2 {
                for j in 0...1 {
                    let x = CGFloat(i * 13 + j * 5), y = CGFloat(j * 11 + abs(i * 4) - 37)
                    disc(.sand, x, y, 10)
                    disc(.ivory, x - 1, y - 1, 9)
                    disc(.milk, x + 3, y - 6, 6)
                    disc(.sun, x - 3, y + 1, 4)
                }
            }
            cut(.coral, -37, -21, .l(35, -21), .l(25, 38), .l(-25, 38))
            for n in -1...1 {
                let x = CGFloat(n * 20), bx = CGFloat(n * 15)
                cut(.milk, x - 6, -20, .l(x + 6, -20), .l(bx + 5, 38), .l(bx - 5, 38))
            }
            line(.brick, 5, -36, -20, 34, -20)
        }
        glint(174, 141, 9)
    }

    func village() {
        disc(.sun, 116, 97, 67)
        at(84, 101, -11, 0.94) {
            box(.teal, -64, -77, 125, 157, 5)
            box(.sand, -61, -73, 115, 147, 5)
            box(.milk, -60, -75, 114, 144, 4)
            box(.ice, -44, -54, 89, 88, 3)
            summit(0, -43, 0.69, .sky, .sea)
            cut(.jade, -44, 19, .q(3, -2, 45, 2), .l(45, 34), .l(-44, 34))
            house(12, 8, .coral, 0.51)
            draw(.ochre, 1.4, -36, 47, .q(-26, 39, -14, 48), .q(-9, 52, 0, 45), .l(22, 47))
            for j in 0...7 {
                let y = CGFloat(17 * j - 65)
                line(.ink, 4, -67, y, -53, y)
            }
        }
        at(150, 101, 16) {
            draw(.umber, 9, 12, 63, .l(-4, 22), .l(3, -9), .l(-8, -35))
            draw(.wood, 5, 1, 20, .l(25, -8), .l(30, -21))
            disc(.teal, -11, -37, 32)
            disc(.green, 15, -27, 24)
            disc(.leaf, -5, -62, 25)
            disc(.olive, -21, -50, 17)
            draw(.wood, 4, 1, -7, .l(-10, -33), .l(2, -65))
            leaf(-7, -37, -55, 27, .leaf)
            leaf(3, -23, 55, 24, .jade)
            for (dx, dy) in [(-29, -33), (19, -34), (0, -54)] { disc(.flame, CGFloat(dx), CGFloat(dy), 4) }
        }
        sprig(148, 174, 29, 0.59)
        pencil(96, 160, 70, 0.86)
    }
}
