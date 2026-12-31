import CoreGraphics

extension PaperStudio {
    func spm() {
        wash(.frost)
        for end: CGFloat in [42, 100, 158] {
            draw(.milk, 16, 100, 168, .c(90, 131, end, 135, end, 79))
            draw(.ochre, 3, 100, 168, .c(90, 131, end, 135, end, 79))
        }
        for x: CGFloat in [64, 136] { box(.ink, x - 6, 125, 12, 49, 2); box(.coral, x - 10, 120, 20, 7, 1) }
        place(.school, 103, 42, 0.73)
        place(.school, 43, 75, 0.50, 0, .coral)
        place(.pen, 162, 72, 0.53, 28)
        place(.cap, 100, 150, 0.87, -6)
    }

    func catchup() {
        wash(.sky)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.notebook, 71, 99, 1.52, -14)
        place(.calendar, 130, 112, 1.26, 12)
        place(.clock, 148, 52, 0.62, 9)
    }

    func macbeth() {
        wash(.lilac)
        place(.book, 93, 103, 1.65, -10)
        place(.dagger, 83, 110, 1.19, 39)
        place(.hand, 127, 123, 0.67, 15)
        place(.crown, 91, 55, 1.05, -9)
    }

    func roadshow() {
        wash(.ice)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.school, 46, 66, 0.6)
        place(.school, 109, 40, 0.58)
        place(.school, 159, 76, 0.55)
        place(.bus, 89, 130, 1.48, -6, .sun)
        place(.book, 153, 136, 0.75, 14)
    }

    func assignments() {
        wash(.sand)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.notebook, 82, 109, 1.6, -12)
        place(.speech, 132, 60, 1.02, 6, .denim)
        place(.pages, 138, 133, 0.94, 13)
        place(.pencil, 54, 100, 0.78, -32)
    }
}
