import CoreGraphics

extension PaperStudio {
    func sport() {
        wash(.sky)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.photo, 64, 88, 1.22, -15)
        place(.people, 64, 80, 0.91, -15)
        place(.photo, 139, 90, 1.13, 14)
        place(.person, 139, 81, 0.71, 14)
        place(.ball, 95, 143, 0.92, -5)
    }

    func sleep() {
        wash(.iris)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.eye, 62, 72, 0.86)
        place(.moon, 137, 61, 1.01, 0, .iris)
        place(.notebook, 92, 129, 1.22, -11)
        place(.ticket, 140, 145, 0.81, 11)
    }

    func support() {
        wash(.sand)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.calendar, 80, 87, 1.45, -8)
        place(.desk, 88, 145, 1.23)
        place(.box, 145, 130, 0.87)
        place(.speech, 144, 68, 0.8, -6)
    }

    func bodyImage() {
        wash(.sky)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.phone, 83, 95, 1.65, -10)
        place(.camera, 84, 91, 0.72, -10)
        place(.photo, 141, 66, 0.84, 14)
        place(.mixer, 136, 132, 0.98, 8)
        place(.tag, 57, 150, 0.63, -13, .coral)
    }

    func lunchAccess() {
        wash(.ivory)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.people, 67, 57, 0.78)
        place(.people, 138, 57, 0.78)
        place(.tray, 98, 118, 1.78, -6)
        place(.clock, 144, 143, 0.85)
    }
}
