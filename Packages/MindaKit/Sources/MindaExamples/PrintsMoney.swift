import CoreGraphics

extension PaperStudio {
    func trade() {
        wash(.sky)
        sailWater(100, 153, 0.92)
        oval(.sand, 49, 130, 39, 10); oval(.sand, 151, 130, 39, 10)
        for i in 0...1 {
            at(101, CGFloat(i * 26 + 76), CGFloat(i * 180)) {
                line(.brick, 4, -15, 0, 15, 0); draw(.brick, 4, 8, -7, .l(16, 0), .l(8, 7))
            }
        }
        place(.clock, 50, 53, 0.64)
        place(.clock, 149, 53, 0.64)
        place(.panel, 47, 107, 0.83, -8)
        place(.desk, 151, 106, 0.89)
        place(.desk, 150, 124, 0.86)
    }

    func traffic() {
        wash(.ice)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        ring(.coral, 4, 82, 110, 43); ring(.ink, 4, 115, 110, 43)
        place(.route, 101, 107, 1.76, -8)
        place(.bus, 61, 72, 0.86, 4, .sun)
        place(.school, 137, 67, 0.83)
        place(.car, 120, 141, 0.95, -8, .coral)
    }

    func rates() {
        wash(.frost)
        place(.dial, 99, 92, 1.38)
        place(.people, 44, 139, 0.72)
        place(.shop, 147, 139, 0.74)
        place(.tag, 148, 48, 0.70, 16, .coral)
        place(.coin, 49, 52, 0.64)
    }

    func automation() {
        wash(.sky)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.person, 50, 86, 0.84)
        place(.person, 157, 86, 0.84)
        place(.robot, 100, 67, 1.13)
        place(.panel, 100, 135, 1.13)
    }

    func championship() {
        wash(.sand)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.school, 92, 65, 1.03)
        place(.shop, 152, 106, 0.75)
        place(.bus, 72, 128, 1.14, 4, .sun)
        place(.ball, 124, 144, 0.74)
    }
}
