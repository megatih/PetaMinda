import CoreGraphics

extension PaperStudio {
    func laptops() {
        wash(.sand)
        place(.laptop, 62, 75, 1.09, -8)
        place(.pages, 62, 72, 0.48, -8)
        place(.laptop, 144, 83, 0.95, 9)
        place(.code, 144, 80, 0.48, 8)
        place(.laptop, 102, 138, 1.16)
        place(.play, 102, 132, 0.45)
        place(.coin, 49, 150, 0.60)
    }

    func campus() {
        wash(.ice)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.route, 96, 105, 1.8, -8)
        place(.school, 68, 63, 0.78, 2)
        place(.house, 143, 98, 0.7)
        place(.audio, 123, 149, 0.8)
    }

    func browser() {
        wash(.frost)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.globe, 56, 61, 0.91)
        place(.pages, 142, 60, 0.87, 12)
        place(.browser, 101, 123, 1.65, -3)
    }

    func offline() {
        wash(.sun)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.book, 83, 94, 1.47, -21)
        place(.pages, 115, 100, 1.53, 13)
        place(.phone, 100, 110, 1.58)
        place(.book, 100, 103, 0.53)
        place(.lock, 145, 145, 0.72, 10)
    }

    func livestream() {
        wash(.ice)
        draw(.ink, 5, 52, 131, .q(43, 173, 74, 162), .l(131, 157), .q(163, 156, 156, 120))
        place(.mic, 56, 84, 1.36, -11)
        place(.mixer, 91, 145, 0.94)
        place(.phone, 148, 90, 1.4, 9)
        place(.mute, 147, 87, 0.55, 9)
    }
}
