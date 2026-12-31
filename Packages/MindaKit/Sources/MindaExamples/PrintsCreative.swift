import CoreGraphics

extension PaperStudio {
    func memories() {
        wash(.sea)
        place(.person, 42, 123, 0.83, 5)
        place(.sun, 122, 73, 0.61)
        place(.tree, 142, 109, 0.59)
        cropOval(112, 97, 62, 62) {
            sailWater(112, 130, 0.89); gull(97, 64)
        }
        ring(.ochre, 11, 112, 97, 65); ring(.sun, 7, 112, 94, 65); arc(.milk, 4, 112, 94, 57, 199, 280);
        glint(163, 52, 11, .milk)
    }

    func mystery() {
        wash(.sand)
        for x: CGFloat in [30, 168] { line(.brick, 4, x, 159, 100, 81) }
        place(.house, 104, 132, 1.39)
        place(.clock, 103, 65, 1.19)
        place(.person, 43, 123, 0.73)
        place(.person, 156, 123, 0.73)
    }

    func cinema() {
        wash(.plum)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.shop, 63, 74, 1.03)
        place(.film, 133, 83, 1.18)
        place(.people, 86, 118, 1.16)
        place(.ticket, 126, 145, 1.15, -12, .coral)
    }

    func festival() {
        wash(.ice)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.flower, 85, 87, 1.54, -10, .coral)
        place(.pages, 146, 112, 0.91, 12)
        place(.ticket, 88, 145, 1.2, 7)
    }

    func band() {
        wash(.lilac)
        puff(133, 57, 0.96)
        glint(47, 147, 12, .coral)
        glint(159, 115, 8, .sun)
        place(.drum, 59, 102, 0.92)
        place(.music, 78, 56, 0.84, -11)
        place(.mic, 142, 82, 1.02)
        place(.mixer, 110, 143, 1.13)
    }
}
