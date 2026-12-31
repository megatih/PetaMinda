import CoreGraphics

extension PaperStudio {
    func plates() {
        wash(.sky)
        place(.globe, 98, 83, 1.84, -12)
        place(.cloud, 149, 53, 0.67)
        place(.tree, 43, 126, 0.55)
        cut(
            .umber, 21, 115, .l(92, 116), .l(102, 102), .l(116, 119), .l(179, 113), .l(160, 148), .l(103, 178),
            .l(47, 151))
        draw(.flame, 10, 32, 124, .l(83, 125), .l(101, 110), .l(120, 128), .l(172, 121))
        draw(.sun, 6, 101, 161, .l(101, 123))
        for x: CGFloat in [66, 135] {
            at(x, 103, x < 100 ? 180 : 0) {
                draw(.milk, 4, -12, 0, .l(12, 0), .l(4, -7)); line(.milk, 4, 12, 0, 4, 7)
            }
        }
    }

    func coaster() {
        wash(.ice)
        for i in 0..<6 {
            let h = CGFloat(i * 8 + 10); box(.teal, CGFloat(i * 10 + 24), 166 - h, 7, h);
            box(.coral, CGFloat(i * 10 + 122), 100 + h, 7, 66 - h)
        }
        draw(.night, 8, 17, 65, .c(60, 75, 57, 137, 102, 137), .c(140, 137, 146, 86, 182, 88))
        place(.car, 101, 117, 0.84, 0, .coral)
        place(.sun, 137, 53, 0.69)
        place(.cloud, 74, 46, 0.7)
    }

    func transit() {
        wash(.night)
        place(.star, 55, 67, 0.91)
        place(.planet, 120, 87, 1.30, -18)
        draw(
            .sun, 4, 17, 128, .l(41, 128), .l(45, 146), .l(53, 146), .l(57, 128), .l(91, 128), .l(95, 146),
            .l(103, 146), .l(107, 128), .l(141, 128), .l(145, 146), .l(153, 146), .l(157, 128), .l(182, 128))
        for i in 0..<9 { line(i % 2 == 0 ? .coral : .ice, 4, CGFloat(i * 9 + 65), 158, CGFloat(i * 9 + 65), 166) }
    }

    func ions() {
        wash(.frost)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.atom, 95, 109, 1.44)
        place(.tag, 48, 57, 0.68, -9)
        place(.tag, 104, 39, 0.66, 0, .coral)
        place(.tag, 154, 59, 0.66, 11, .denim)
    }

    func lake() {
        wash(.sky)
        place(.net, 101, 73, 1.46, -14)
        place(.fish, 62, 135, 0.73, 3, .coral)
        place(.tree, 159, 113, 0.65)
        sailWater(100, 148, 0.94)
    }
}
