import CoreGraphics

extension PaperStudio {
    func glint(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ tone: Pigment = .sun) {
        at(x, y, 0, radius / 10) {
            cut(tone, 0, -12, .q(1, -2, 10, 0), .q(1, 2, 0, 12), .q(-1, 2, -10, 0), .q(-1, -2, 0, -12))
        }
    }

    func leaf(
        _ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ length: CGFloat, _ tone: Pigment = .jade,
        _ vein: Pigment = .ivory
    ) {
        at(x, y, angle, length / 50) {
            cut(tone, 0, 0, .q(-19, -25, 0, -50), .q(24, -23, 0, 0))
            fade(0.24) { cut(.night, 0, 0, .q(-19, -25, 0, -50), .q(-2, -31, 0, 0)) }
            draw(vein, 1.05, 0, 0, .q(-3, -19, 0, -40))
        }
    }

    func sprig(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ scale: CGFloat = 1, _ color: Pigment = .green) {
        at(x, y, angle, scale) {
            draw(color, 2, 0, 0, .q(-6, -27, 1, -64))
            leaf(-2, -10, -58, 34, color)
            leaf(-2, -17, 46, 35, .leaf)
            leaf(-2, -34, -44, 31, .teal)
            leaf(-1, -42, 50, 29, color)
            leaf(0, -55, 15, 31, .olive)
            disc(.coral, -9, -61, 4)
            disc(.coral, -14, -54, 3)
        }
    }

    func puff(_ x: CGFloat, _ y: CGFloat, _ scale: CGFloat = 1, _ color: Pigment = .milk) {
        at(x, y, 0, scale) {
            cut(
                color, -32, 0, .q(-28, -9, -19, -7), .c(-15, -25, 5, -25, 12, -10), .q(25, -12, 32, 0),
                .q(0, 2, -32, 0))
        }
    }

    func gull(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat = 0, _ color: Pigment = .ink) {
        at(x, y, angle) {
            cut(color, -11, -4, .q(-4, -7, 0, -1), .q(3, -7, 12, -5), .q(3, -3, 0, 4), .q(-4, -3, -11, -4))
        }
    }

    func sailWater(_ x: CGFloat = 100, _ y: CGFloat = 155, _ scale: CGFloat = 1) {
        at(x, y, 0, scale) {
            cut(
                .sea, -90, -8, .q(-75, 1, -55, -5), .q(-40, -12, -14, -4), .q(1, 2, 30, -6),
                .q(47, -11, 60, -4), .q(77, 2, 91, -6), .q(72, 13, 52, 12), .q(29, 27, -8, 16),
                .q(-57, 24, -90, -8))
            cut(
                .jade, -90, -8, .q(-75, 1, -55, -5), .q(-40, -12, -14, -4), .q(1, 2, 30, -6),
                .q(47, -11, 60, -4), .q(77, 2, 91, -6), .q(63, 10, 38, 4), .q(-1, 15, -17, 5), .q(-51, 13, -90, -8)
            )
            draw(.ice, 2, -60, -1, .q(-42, -6, -25, 0))
            draw(.ice, 2, 25, -1, .q(41, -8, 54, -3))
            draw(.sky, 2, -28, 12, .q(-17, 9, 7, 12))
            draw(.sea, 2, -49, 22, .q(-35, 20, -26, 23))
            line(.jade, 1.5, 5, 24, 22, 23)
        }
    }

    func summit(_ x: CGFloat, _ y: CGFloat, _ scale: CGFloat = 1, _ shadow: Pigment = .ink, _ side: Pigment = .sea)
    {
        at(x, y, 0, scale) {
            cut(side, -59, 74, .l(-30, 36), .l(-24, 32), .l(0, 0), .l(22, 27), .l(26, 29), .l(62, 74))
            cut(shadow, 0, 0, .l(22, 27), .l(26, 29), .l(62, 74), .l(11, 74), .l(-5, 48), .l(3, 52), .l(-3, 27))
            cut(
                .ice, -30, 36, .l(-24, 32), .l(0, 0), .l(22, 27), .l(26, 29), .l(37, 43), .l(17, 32),
                .l(22, 41), .l(4, 27), .l(-5, 37), .l(-7, 22))
            cut(.milk, -30, 36, .l(-24, 32), .l(0, 0), .l(-6, 19), .l(-5, 29), .l(-7, 22))
        }
    }

    func moon(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat) {
        at(x, y, -18, size / 60) {
            cut(.sun, 8, -30, .c(-34, -15, -9, 38, 30, 14), .c(9, 52, -42, 28, -30, -10), .q(-21, -34, 8, -30))
            draw(.ivory, 1.4, -26, -6, .q(-25, -15, -15, -21))
        }
    }
}
