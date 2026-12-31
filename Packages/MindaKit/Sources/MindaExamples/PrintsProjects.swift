import CoreGraphics

extension PaperStudio {
    func yearbook() {
        wash(.sky)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.pages, 66, 95, 1.28, -16)
        place(.pages, 105, 91, 1.48, -4)
        place(.pages, 136, 103, 1.32, 15)
        place(.clock, 57, 139, 0.88)
        place(.photo, 127, 144, 0.87, -5)
    }

    func fieldTrip() {
        wash(.ice)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.notebook, 97, 98, 1.71, -5)
        place(.route, 64, 69, 0.92, -7)
        place(.bus, 113, 135, 1.19, 4, .sun)
        place(.coin, 146, 67, 0.68)
    }

    func graduation() {
        wash(.sand)
        draw(.ink, 6, 65, 171, .l(99, 89), .l(133, 171)); line(.teal, 7, 26, 91, 174, 112)
        place(.cap, 100, 58, 1.26)
        place(.pages, 55, 128, 0.89, -10)
        place(.money, 147, 142, 0.98, 12, .coral)
    }

    func grant() {
        wash(.frost)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.pages, 48, 81, 0.79, -18)
        place(.pages, 94, 59, 0.92)
        place(.pages, 139, 75, 0.88, 14)
        place(.box, 98, 138, 1.3)
        place(.clock, 155, 129, 0.72)
        place(.coin, 67, 135, 0.51)
    }

    func robotics() {
        wash(.ice)
        for i in 0..<12 {
            at(100, 100, CGFloat(i * 30)) {
                place(.badge, 0, -78, 0.42, CGFloat(-i * 30), i % 2 == 0 ? .coral : .teal)
            }
        }
        place(.robot, 102, 96, 1.31)
        place(.box, 104, 139, 0.81)
    }
}
