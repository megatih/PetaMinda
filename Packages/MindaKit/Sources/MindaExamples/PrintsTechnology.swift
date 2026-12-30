import CoreGraphics

extension PaperStudio {

    func parcel(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat = 0, _ scale: CGFloat = 1) {
        at(x, y, angle, scale) {
            cut(.sand, -29, -17, .l(0, -29), .l(29, -19), .l(1, -6))
            cut(.ochre, -29, -17, .l(1, -6), .l(1, 30), .l(-29, 17))
            cut(.wood, 29, -19, .l(1, -6), .l(1, 30), .l(29, 16))
            cut(.ivory, -18, -21, .l(-11, -24), .l(17, -14), .l(10, -10))
            cut(.flame, 10, -10, .l(17, -14), .l(17, 1), .l(10, 4))
            cut(.milk, -23, -8, .l(-9, -3), .l(-9, 9), .l(-23, 4))
            line(.wood, 1.3, -21, -4, -13, -1)
            line(.wood, 1, -21, 0, -16, 2)
        }
    }

    func robot() {
        line(.ink, 6, 56, 108, 56, 31)
        disc(.brick, 56, 24, 12); disc(.coral, 54, 21, 10); disc(.sand, 50, 18, 3)
        draw(.ochre, 3, 74, 14, .q(86, 20, 92, 31))
        draw(.sun, 3, 86, 11, .q(98, 14, 102, 25))
        parcel(121, 60, -2, 1.49)
        for x in [CGFloat(65), 147] {
            disc(.night, x, 146, 25)
            disc(.slate, x, 148, 18)
        }
        box(.teal, 22, 85, 148, 69, 29)
        box(.jade, 21, 80, 148, 61, 29)
        box(.night, 18, 99, 94, 59, 22)
        box(.milk, 19, 91, 97, 54, 23)
        box(.ink, 30, 98, 70, 32, 14)
        for x in [CGFloat(46), 77] {
            oval(.frost, x, 113, 4.5, 8)
            disc(.milk, x - 1, 110, 2)
        }
        box(.ivory, 42, 136, 53, 4, 2)
        box(.teal, 127, 98, 33, 5, 2)
        box(.teal, 127, 108, 25, 4, 2)
        disc(.coral, 158, 125, 6)
        for x in [CGFloat(57), 124] {
            disc(.night, x, 159, 25)
            disc(.ink, x - 4, 158, 22)
            disc(.sun, x - 5, 158, 14)
            ring(.ochre, 2, x - 5, 158, 9)
            disc(.ivory, x - 6, 157, 5)
        }
        glint(21, 49, 9)
        line(.jade, 3, 169, 109, 189, 109)
        line(.teal, 4, 174, 121, 187, 121)
        line(.sky, 2, 174, 131, 179, 131)
    }

    func handset(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat = 0, _ scale: CGFloat = 1) {
        at(x, y, angle, scale) {
            box(.night, -35, -60, 72, 132, 13)
            box(.teal, -38, -64, 72, 132, 13)
            box(.ink, -35, -63, 66, 128, 10)
            box(.frost, -32, -58, 60, 116, 9)
            cut(.sky, -31, 12, .q(-14, -28, 26, -35), .l(26, 47), .l(-31, 47))
            cut(.jade, -31, 19, .q(1, 1, 27, 9), .l(27, 51), .q(27, 58, 17, 58), .l(-23, 58), .q(-31, 57, -31, 47))
            box(.night, -14, -60, 23, 8, 4)
            disc(.jade, 4, -56, 1.6)
            line(.milk, 2, -13, 52, 10, 52)
            box(.sun, -40, -35, 4, 14, 2)
            box(.sun, -40, -17, 4, 14, 2)
        }
    }

    func signal() {
        disc(.ink, 100, 101, 82)
        for (x, y) in [(43, 119), (53, 90), (96, 32), (84, 135), (52, 146), (162, 73), (130, 63), (30, 86)] {
            disc(.ivory, CGFloat(x), CGFloat(y), 1.5)
        }
        glint(156, 57, 10)
        glint(75, 153, 6, .milk)
        at(76, 57, -23) {
            line(.ivory, 5, -65, 0, 66, 0)
            for c in [-68, 27] {
                let x = CGFloat(c)
                box(.sky, x, -18, 40, 36, 2)
                for i in 0..<4 {
                    for j in 0..<3 {
                        box(.denim, x + 2 + CGFloat(9 * i), -16 + CGFloat(j * 11), 8, 10)
                    }
                }
            }
            box(.ochre, -20, -22, 40, 38, 4)
            box(.sun, -21, -22, 31, 38, 4)
            box(.coral, -15, -28, 27, 8, 3)
            line(.ivory, 7, 1, 15, 1, 27)
            cut(.ivory, -25, 31, .q(2, -3, 26, 31))
            oval(.terracotta, 1, 31, 25, 8)
            oval(.brick, 1, 31, 20, 6)
            line(.sand, 3, 1, 31, 1, 42)
            disc(.coral, 1, 43, 4)
        }
        for n in 0..<3 { arc(.sun, 3.5, 93, 92, CGFloat(13 + n * 10), 48, 138) }
        handset(143, 143, 19, 0.68)
        at(142, 140, 19) {
            for n in 0..<3 {
                box(.milk, CGFloat(n * 10 - 13), CGFloat(3 - n * 8), 6, CGFloat(n * 8 + 9), 2)
            }
        }
    }

    func phone() {
        func slab(_ x: CGFloat, _ y: CGFloat, _ face: Pigment, _ edge: Pigment) {
            at(x, y) {
                cut(edge, -72, 15, .l(25, -24), .l(72, -15), .l(72, -8), .l(-26, 34), .l(-72, 22))
                cut(face, -72, 15, .l(25, -27), .l(72, -15), .l(-26, 27))
            }
        }
        for x in [CGFloat(43), 125, 158] {
            draw(.ochre, 2, x, 53, .l(x, 69))
            draw(.ochre, 2, x, 116, .l(x, 144))
        }
        slab(99, 149, .jade, .pine)
        at(130, 135, -17) {
            oval(.ink, -15, -2, 8, 6); oval(.sky, -15, -2, 5, 3)
            oval(.ink, 0, 6, 8, 6); oval(.lime, 0, 6, 5, 3)
            oval(.ivory, 6, -3, 5, 3)
        }
        slab(99, 97, .green, .ink)
        cut(.sun, 46, 113, .l(98, 90), .l(133, 99), .l(79, 122))
        cut(.ivory, 44, 109, .l(98, 86), .l(133, 95), .l(79, 118))
        cut(.ochre, 74, 107, .l(84, 98), .l(92, 100), .l(104, 95), .l(95, 104), .l(87, 102))
        cut(.ink, 111, 85, .l(124, 79), .l(147, 85), .l(134, 90))
        for i in 0...2 { oval(.sun, CGFloat(65 + i * 9), CGFloat(98 - i * 4), 3, 2) }
        oval(.coral, 137, 77, 5, 3)
        slab(99, 45, .night, .teal)
        cut(.sky, 39, 60, .l(123, 23), .l(161, 31), .l(74, 68))
        cut(.ice, 57, 62, .l(76, 44), .l(109, 30), .l(71, 66))
        cut(.jade, 84, 64, .l(136, 26), .l(161, 31))
        line(.night, 4, 139, 28, 145, 29)
        glint(36, 34, 9)
        glint(176, 117, 13, .coral)
        glint(35, 184, 5, .jade)
    }

    func power() {
        cut(.sea, 26, 35, .l(66, 15), .l(156, 23), .l(117, 44))
        cut(.pine, 115, 43, .l(156, 23), .l(156, 139), .l(115, 169))
        box(.ink, 22, 34, 100, 139, 6)
        box(.night, 27, 40, 89, 127, 3)
        for n in 0..<5 {
            let y = CGFloat(n * 24) + 44
            box(.slate, 30, y, 83, 21, 2)
            box(.ink, 32, y + 2, 81, 18, 2)
            for i in 0...1 { disc(i == 0 ? .sun : .coral, CGFloat(i * 10 + 40), y + 10, 3) }
            for j in 0..<6 {
                line(.frost, 1.6, CGFloat(68 + j * 7), y + 7, CGFloat(65 + j * 7), y + 14)
            }
        }
        at(136, 134) {
            disc(.night, 0, 0, 55)
            disc(.sun, -2, -3, 54)
            disc(.ink, -2, -3, 48)
            ring(.sky, 1.6, -2, -3, 43)
            for n in 0..<5 {
                at(-2, -3, CGFloat(n * 72)) {
                    cut(.frost, -3, -6, .c(-27, -49, 15, -46, 21, -31), .q(23, -19, 6, -5))
                    cut(.jade, -3, -6, .q(-19, -35, 4, -40), .q(-1, -24, 6, -5))
                }
            }
            disc(.teal, -2, -3, 14)
            disc(.milk, -2, -3, 11)
            disc(.sun, -2, -3, 7)
        }
        draw(.coral, 4, 164, 66, .q(178, 50, 170, 35))
        draw(.sun, 3, 175, 73, .q(192, 57, 184, 43))
        glint(38, 21, 9, .sun)
    }
}
