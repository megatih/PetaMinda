import CoreGraphics

extension PaperStudio {
    func groupChat() {
        wash(.sky)
        for x: CGFloat in [44, 104, 155] { line(.ink, 5, 101, 69, x, 126) }
        place(.speech, 102, 69, 1.49)
        place(.heart, 44, 133, 0.78, -12, .coral)
        place(.person, 104, 130, 0.94)
        place(.lock, 155, 133, 0.71)
    }

    func vote() {
        wash(.frost)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.mic, 51, 77, 1.09, -5)
        place(.mic, 149, 77, 1.09, 6)
        place(.vote, 101, 126, 1.45)
    }

    func publicSpace() {
        wash(.ivory)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.route, 100, 110, 1.8)
        place(.music, 52, 67, 0.88, -6)
        place(.book, 140, 67, 0.83, 14)
        place(.desk, 97, 136, 1.02)
    }

    func uniform() {
        wash(.ice)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.shirt, 73, 105, 1.42, -11, .denim)
        place(.shirt, 130, 109, 1.28, 8)
        place(.tag, 70, 144, 0.92, -10, .coral)
        place(.badge, 144, 61, 0.75)
    }

    func supplies() {
        wash(.frost)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.box, 66, 117, 1.16)
        place(.route, 140, 112, 1.00, 12)
        place(.calendar, 110, 60, 0.97)
        place(.heart, 65, 123, 0.46, 0, .coral)
    }
}
