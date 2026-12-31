import CoreGraphics

extension PaperStudio {
    func president() {
        wash(.frost)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.people, 52, 73, 0.85)
        place(.calendar, 146, 63, 0.81, 12)
        place(.person, 98, 109, 1.71)
        place(.badge, 115, 148, 0.57, 0, .coral)
        place(.robot, 42, 140, 0.62, 6)
    }

    func placement() {
        wash(.sand)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.badge, 57, 55, 0.81, -10)
        place(.badge, 135, 57, 0.82, 14)
        place(.mic, 59, 125, 1.16)
        place(.laptop, 132, 126, 1.13)
        place(.code, 132, 121, 0.60)
    }

    func speech() {
        wash(.sky)
        place(.mic, 100, 73, 1.49, -4)
        place(.people, 55, 143, 0.84)
        place(.people, 100, 136, 0.91)
        place(.people, 147, 143, 0.84)
    }

    func career() {
        wash(.ice)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.notebook, 56, 69, 0.99, -14)
        place(.pen, 70, 68, 0.66, 38)
        place(.route, 142, 63, 0.89, 13)
        place(.laptop, 96, 129, 1.37)
        place(.house, 96, 123, 0.55)
    }

    func scholarship() {
        wash(.sand)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.pages, 95, 105, 1.67, 4)
        place(.laptop, 62, 76, 0.89, -6)
        place(.people, 126, 121, 1.23)
        place(.pen, 152, 82, 0.87, 29)
    }
}
