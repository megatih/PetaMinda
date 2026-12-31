import CoreGraphics

extension PaperStudio {
    func moving() {
        wash(.sky)
        place(.globe, 100, 83, 1.73)
        place(.calendar, 103, 93, 0.95, -6)
        place(.suitcase, 57, 139, 1.05, -8, .coral)
        place(.people, 147, 135, 0.95)
        glint(105, 74, 9, .coral); draw(.milk, 4, 18, 87, .q(49, 19, 134, 28))
    }

    func esports() {
        wash(.lilac)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        draw(.ink, 6, 55, 86, .l(55, 105), .l(145, 105), .l(145, 86)); line(.ink, 5, 100, 105, 100, 120)
        place(.game, 59, 71, 1.04, -11)
        place(.game, 143, 71, 1.04, 10, .denim)
        place(.box, 96, 137, 1.05)
        place(.heart, 96, 141, 0.48, 0, .coral)
    }

    func channel() {
        wash(.ivory)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.notebook, 78, 105, 1.40, -8)
        place(.camera, 80, 80, 1.12, -6)
        place(.pad, 140, 116, 1.13, 8)
        place(.pen, 43, 126, 0.74, -14)
    }

    func chores() {
        wash(.sky)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.people, 103, 61, 1.05)
        place(.calendar, 64, 125, 1.06, -10)
        place(.clock, 140, 129, 0.99, 6)
    }

    func studySpace() {
        wash(.frost)
        place(.lamp, 55, 80, 0.85)
        place(.book, 137, 74, 0.83, 14)
        place(.desk, 98, 132, 1.72)
        place(.calendar, 91, 107, 0.67)
    }
}
