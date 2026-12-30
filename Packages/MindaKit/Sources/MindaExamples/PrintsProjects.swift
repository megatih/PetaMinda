import CoreGraphics

extension PaperStudio {

    func drill() {
        for n in 0...3 {
            arc(n % 2 == 0 ? .jade : .teal, 6, 84, 107, CGFloat(42 + n * 20), -58, 25)
            arc(n % 2 == 0 ? .sun : .coral, 4, 94, 102, CGFloat(32 + n * 17), 122, 173)
        }
        at(91, 120, -12) {
            box(.night, -33, -116, 13, 77, 6)
            box(.teal, -31, -115, 6, 59, 3)
            box(.night, -38, -68, 23, 25, 3)
            box(.ink, 6, -75, 22, 25, 3)
            box(.night, 7, -65, 21, 15, 2)
            box(.ink, -50, -40, 13, 41, 6)
            box(.ink, -43, -55, 90, 119, 13)
            box(.coral, -46, -58, 86, 119, 12)
            box(.flame, -41, -53, 76, 104, 9)
            box(.ink, -36, -48, 66, 39, 5)
            box(.frost, -31, -43, 55, 28, 4)
            for i in 0...3 {
                let x = CGFloat(6 * i) - 26
                box(.ink, x, -26 - CGFloat(4 * i), 4, CGFloat(4 * i + 6), 0.6)
            }
            disc(.jade, 14, -28, 5)
            for n in 0...3 { line(.brick, 4, -25, CGFloat(n * 7), 18, CGFloat(n * 7)) }
            disc(.brick, -23, 37, 8); disc(.sun, -23, 35, 7)
            box(.ink, -9, 31, 32, 11, 5)
            line(.sky, 2, -2, 34, 12, 34)
        }
        glint(131, 45, 8)
    }

    func football(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ angle: CGFloat = -18) {
        at(x, y, angle, radius / 50) {
            disc(.slate, 0, 1, 50)
            disc(.milk, -1, -1, 49)
            cropOval(-1, -1, 49, 49) {
                cut(.ink, 0, -20, .l(19, -6), .l(12, 16), .l(-12, 16), .l(-19, -6))
                for i in 0..<5 {
                    at(0, 0, CGFloat(i * 72)) {
                        line(.ink, 2, 0, -19, 0, -36)
                        cut(.ink, -15, -44, .l(0, -35), .l(15, -44), .l(12, -57), .l(-13, -57))
                        draw(.ink, 2, 13, -44, .q(25, -39, 38, -27))
                    }
                }
                fade(0.21) { cut(.ink, 15, -51, .q(62, 14, -27, 52), .l(54, 56), .l(54, -51)) }
            }
        }
    }

    func field() {
        disc(.sky, 97, 94, 82)
        puff(48, 69, 1); puff(117, 42, 1.21)
        oval(.green, 100, 149, 90, 29)
        oval(.leaf, 99, 143, 89, 24)
        line(.ivory, 3, 25, 139, 175, 139)
        for i in 0...12 {
            let x = CGFloat(10 * i) + 40
            line(.teal, 1, x, 61, x + 8, 126)
        }
        for i in 0...6 {
            let y = CGFloat(10 * i) + 65
            line(.teal, 1, 38, y, 168, y)
        }
        draw(.ochre, 9, 36, 135, .l(36, 58), .l(167, 58), .l(167, 135))
        draw(.milk, 7, 34, 135, .l(34, 56), .l(165, 56), .l(165, 135))
        oval(.green, 105, 168, 51, 8)
        football(104, 128, 56, 16)
        cut(.coral, 37, 105, .l(17, 152), .l(57, 152))
        box(.ivory, 25, 133, 23, 6)
        box(.brick, 13, 149, 48, 6, 3)
        glint(155, 35, 10)
    }

    func tape(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ scale: CGFloat = 1) {
        at(x, y, angle, scale) {
            box(.night, -77, -47, 155, 104, 9)
            box(.ink, -79, -52, 154, 103, 9)
            box(.ivory, -70, -43, 136, 68, 6)
            box(.flame, -70, -25, 136, 7)
            box(.coral, -70, -18, 136, 16)
            box(.jade, -70, -2, 136, 9)
            box(.night, -56, -19, 108, 36, 17)
            box(.slate, -20, -11, 36, 20, 5)
            box(.sand, -12, -8, 20, 14, 3)
            for dx in [CGFloat(-37), 33] {
                disc(.milk, dx, -1, 13)
                disc(.ink, dx, -1, 9)
                for n in 0...5 { at(dx, -1, CGFloat(n * 60)) { box(.ivory, -1, -10, 3, 4) } }
            }
            cut(.teal, -40, 29, .l(35, 29), .l(50, 51), .l(-54, 51))
            for dx in [CGFloat(-35), 31, -18, 16] { disc(.night, dx, 43, 3) }
            line(.ochre, 1.8, -57, -34, 24, -34)
        }
    }

    func archive() {
        at(98, 77, 13) {
            box(.ochre, -78, -54, 156, 111, 9)
            box(.sun, -79, -58, 153, 108, 8)
            box(.milk, -70, -49, 133, 85, 4)
            box(.coral, -53, -36, 31, 59, 3)
            for i in 0...4 { box(i == 0 ? .teal : .sand, -11, CGFloat(i * 10) - 33, 58, 5, 2) }
            box(.ochre, 63, -42, 7, 49, 3)
        }
        draw(.wood, 5, 41, 144, .c(-12, 170, 64, 196, 93, 165), .c(116, 145, 178, 181, 176, 145))
        tape(96, 119, -13, 0.99)
        glint(23, 41, 10, .jade); glint(179, 161, 9)
    }

    func canteen() {
        leaf(70, 96, 27, 70, .green)
        leaf(52, 96, -34, 70, .leaf)
        carrot(76, 59, 9, 0.67); apple(49, 67, -9, 0.82)
        cut(.teal, 18, 80, .l(116, 80), .l(106, 172), .q(83, 186, 30, 172))
        cut(.jade, 17, 80, .l(98, 80), .l(90, 166), .q(70, 176, 29, 166))
        box(.pine, 11, 76, 111, 14, 5)
        box(.green, 10, 75, 110, 10, 5)
        draw(.night, 5, 16, 92, .q(59, 146, 114, 92))
        line(.sun, 8, 48, 115, 77, 115)
        leaf(61, 157, -36, 36, .ivory, .green)
        leaf(63, 159, 26, 34, .ivory, .green)
        box(.wood, 134, 88, 17, 38)
        cut(.coral, 120, 119, .l(161, 119), .l(181, 176), .l(101, 176))
        box(.brick, 96, 171, 90, 10, 4)
        cut(.ink, 94, 72, .l(189, 72), .q(182, 99, 142, 100), .q(105, 99, 94, 72))
        oval(.sky, 142, 72, 48, 9)
        oval(.sea, 142, 73, 42, 5)
        dial(141, 136, 32, scale: true)
        glint(142, 38, 11)
        glint(121, 48, 6, .coral)
    }
}
