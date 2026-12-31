import CoreGraphics

extension PaperStudio {
    func debateTrip() {
        wash(.frost)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.trophy, 103, 65, 1.23, -5)
        place(.bag, 54, 130, 0.96, -12, .rose)
        place(.notebook, 145, 122, 0.98, 12)
        place(.badge, 98, 138, 0.77, 8)
        place(.coin, 159, 52, 0.5)
    }

    func magazine() {
        wash(.sun)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.pages, 95, 101, 1.66, -5)
        place(.photo, 52, 68, 0.83, -17)
        place(.shop, 144, 78, 0.87, 10)
        place(.ticket, 121, 141, 1.02, -10, .coral)
    }

    func studio() {
        wash(.ice)
        cut(.teal, 28, 74, .l(172, 74), .l(118, 114), .l(82, 114))
        for x: CGFloat in [68, 93, 118, 143] { disc(.milk, x, 85, 4) }
        place(.speech, 50, 49, 0.62, -6)
        place(.speech, 105, 40, 0.57, 7, .coral)
        place(.speech, 150, 57, 0.49, 12, .denim)
        place(.notebook, 106, 136, 1.06, 5)
        place(.pencil, 150, 136, 0.8, 37)
    }

    func bookSwap() {
        wash(.sky)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.book, 84, 94, 1.70, -10)
        place(.tag, 139, 70, 0.92, 23, .coral)
        place(.money, 123, 139, 1.06, -9)
        place(.person, 42, 140, 0.68, 5)
    }

    func calculators() {
        wash(.ivory)
        place(.people, 92, 60, 1.1)
        place(.desk, 99, 137, 1.57)
        place(.ticket, 138, 106, 1.05, 15)
        place(.calc, 65, 100, 1.28, -9)
    }
}
