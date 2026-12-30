import CoreGraphics

extension PaperStudio {

    func claims() {
        at(82, 89, -10) {
            box(.teal, -62, -68, 135, 151, 5)
            box(.sand, -65, -66, 130, 152, 7)
            box(.ivory, -64, -69, 126, 149, 6)
            box(.milk, -65, -71, 125, 148, 6)
            box(.ink, -54, -59, 101, 12, 2)
            line(.teal, 2, -53, -42, 48, -42)
            box(.jade, -54, -35, 48, 43, 2)
            cut(.coral, -31, -16, .c(-40, -32, -60, -16, -31, 2), .c(-1, -16, -22, -32, -31, -16))
            draw(.milk, 1.8, -45, -10, .l(-36, -10), .l(-32, -15), .l(-29, -8), .l(-26, -10), .l(-16, -10))
            for i in 0...5 {
                let y = CGFloat(i * 8 - 34)
                box(i % 3 == 0 ? .teal : .ink, 3, y, i % 2 == 1 ? 35 : 45, 4, 2)
            }
            for i in 0...5 {
                let y = CGFloat(i * 9 + 17)
                box(.slate, -54, y, i % 2 == 0 ? 29 : 39, 4, 2)
                box(i == 0 ? .coral : .ink, -9, y, 58, 4, 2)
            }
        }
        loupe(101, 95, 2, 0.92)
        glint(161, 49, 10)
    }

    func streets() {
        disc(.ivory, 92, 97, 82)
        cropOval(92, 97, 82, 82) {
            box(.sky, 30, 38, 144, 100)
            puff(104, 63, 1.04)
            box(.ochre, 92, 85, 60, 62)
            box(.terracotta, 135, 42, 42, 99)
            for j in 0..<3 {
                let x = CGFloat(102 + 14 * j)
                box(.ink, x, 95, 10, 22)
                box(.milk, x + 2, 99, 6, 16)
            }
            box(.leaf, 8, 118, 170, 45)
            cut(.sand, 10, 152, .l(168, 113), .l(189, 143), .l(18, 205))
            draw(.milk, 3, 25, 150, .l(176, 110))
            line(.ochre, 1.5, 57, 142, 75, 165)
            line(.ochre, 1.5, 101, 130, 116, 155)
        }
        tree(52, 137, 0.77)
        bench(63, 134, 1.13)
        at(138, 143, 12, 0.93) {
            draw(.ink, 5, -28, 25, .l(20, 25), .l(20, -69), .q(22, -78, 32, -78), .l(36, -78))
            line(.teal, 7, 29, -78, 39, -78)
            box(.brick, -26, -37, 47, 61, 6)
            box(.coral, -26, -40, 43, 60, 7)
            box(.flame, -28, -41, 48, 17, 5)
            box(.sand, -7, -31, 8, 13, 3)
            line(.rose, 2, -19, -6, 11, -6)
            for x in [CGFloat(-18), 14] {
                disc(.night, x, 30, 10); disc(.sun, x, 30, 5)
            }
        }
    }

    func dial(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, scale: Bool = false) {
        at(x, y, 0, r / 50) {
            disc(.ink, 1, 4, 51)
            disc(.teal, 0, 0, 51)
            ring(.jade, 2, 0, 0, 48)
            disc(.milk, 0, 0, 44)
            for i in 0...59 {
                at(0, 0, CGFloat(i * 6)) {
                    line(i % 5 == 0 ? .ink : .ochre, i % 5 == 0 ? 2.8 : 1, 0, -40, 0, i % 5 == 0 ? -33 : -38)
                }
            }
            if scale {
                cut(.coral, -6, 3, .l(23, -24), .l(4, 6))
                arc(.sun, 4, 0, 0, 29, 102, 168)
                arc(.jade, 4, 0, 0, 29, 175, 255)
                arc(.coral, 4, 0, 0, 29, 262, 367)
            } else {
                draw(.ink, 5, 0, -28, .l(0, 0), .l(18, 9))
                line(.coral, 1.8, 10, -9, -21, 22)
            }
            disc(.coral, 0, 0, 5)
            disc(.sun, 0, 0, 2)
        }
    }

    func shift() {
        dial(100, 84, 71)
        func badge(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ tone: Pigment) {
            at(x, y, angle) {
                box(.ink, -42, -23, 84, 59, 5)
                box(tone, -42, -26, 84, 59, 6)
                box(.milk, -36, -16, 72, 42, 3)
                box(.sand, -10, -38, 20, 24, 4)
                disc(.wood, 0, -31, 3)
                disc(.ice, -18, 4, 15)
                disc(.teal, -18, 1, 6)
                cut(.ink, -29, 17, .q(-18, -2, -7, 17))
                line(tone, 4, 3, -4, 27, -4)
                line(.slate, 2, 4, 4, 25, 4)
                line(.slate, 2, 4, 11, 15, 11)
            }
        }
        badge(58, 145, 11, .coral); badge(140, 142, -14, .jade)
        glint(29, 55, 11); glint(172, 38, 6, .coral)
    }

    func cycle() {
        disc(.sun, 100, 90, 68)
        puff(51, 73, 1.3); puff(131, 41, 0.84)
        gull(86, 44, 4)
        for x in [CGFloat(46), 154] {
            disc(.ivory, x, 138, 36)
            for i in 0..<10 { at(x, 138, CGFloat(i * 36)) { line(.ochre, 1, 0, 0, 0, 34) } }
            ring(.night, 8, x, 138, 35)
            ring(.teal, 2, x, 138, 31)
            disc(.ink, x, 138, 6)
        }
        draw(.jade, 8, 46, 138, .l(81, 95), .l(132, 94), .l(91, 138), .l(46, 138))
        draw(.teal, 7, 91, 138, .l(75, 83))
        draw(.teal, 7, 154, 138, .q(139, 107, 130, 85), .l(122, 65), .l(108, 65))
        line(.ink, 8, 104, 65, 116, 65)
        cut(.wood, 57, 75, .q(51, 90, 75, 88), .l(91, 82), .q(86, 74, 57, 75))
        disc(.ink, 91, 138, 11)
        disc(.coral, 91, 138, 6)
        line(.ink, 4, 91, 138, 101, 152); line(.wood, 6, 95, 153, 108, 153)
        line(.coral, 5, 25, 96, 36, 96)
        line(.slate, 4, 32, 96, 76, 96)
        at(155, 80, 2) {
            for (i, tone) in [Pigment.brick, .sea, .night].enumerated() {
                at(CGFloat(i * 13) - 13, 0, CGFloat(i * 15 - 12)) {
                    box(tone, -6, -32, 12, 36, 2)
                    line(.ivory, 2, -3, -28, 3, -28)
                }
            }
            cut(.ochre, -26, -14, .l(27, -14), .l(21, 13), .l(-16, 13))
            for i in -2...2 {
                line(.sand, 2, CGFloat(i * 9), -13, CGFloat(i * 7), 11)
            }
            line(.wood, 4, -25, -13, 25, -13)
            line(.wood, 3, -20, 1, 22, 1)
        }
        glint(28, 50, 9, .coral)
    }
}
