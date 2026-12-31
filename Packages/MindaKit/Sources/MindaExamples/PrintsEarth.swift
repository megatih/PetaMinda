import CoreGraphics

extension PaperStudio {
    func beach() {
        wash(.sky)
        place(.sun, 141, 48, 0.73)
        place(.house, 55, 81, 0.83)
        place(.house, 107, 62, 0.60)
        place(.tree, 33, 104, 0.46)
        cut(.sand, 24, 88, .q(57, 131, 97, 94), .q(152, 50, 182, 96), .l(169, 128), .l(44, 139))
        for i in 0..<3 {
            at(0, CGFloat(i * 13)) {
                draw(i == 2 ? .sea : .teal, 6, 19, 108, .q(48, 150, 107, 101), .q(151, 67, 181, 101))
            }
        }
        sailWater(110, 158, 0.8); gull(91, 37); gull(132, 61, 7)
    }

    func corridor() {
        wash(.leaf)
        draw(.ink, 24, 60, 179, .q(99, 130, 102, 99), .q(105, 38, 148, 18))
        for i in 0..<9 { disc(.milk, CGFloat(128 - i * 7), CGFloat(31 + i * 17), 2) }
        for i in 0..<9 where !(3...5).contains(i) {
            oval(.umber, CGFloat(31 + i * 17), CGFloat(i % 2 * 8 + 87), 4, 6)
        }
        place(.tree, 54, 74, 1.05)
        place(.tree, 155, 123, 1.01)
        place(.tree, 131, 144, 0.76)
    }

    func pacific() {
        wash(.frost)
        sailWater(100, 132, 0.93); draw(.coral, 12, 31, 108, .q(117, 114, 167, 105))
        draw(.night, 4, 155, 89, .l(60, 89), .l(70, 80)); line(.night, 4, 60, 89, 70, 98)
        place(.cloud, 46, 69, 1.01)
        place(.cloud, 104, 55, 0.87)
        place(.sun, 152, 56, 0.71)
    }

    func garden() {
        wash(.ice)
        sprig(43, 146, -24, 0.81)
        sprig(156, 152, 20, 0.82, .teal)
        place(.route, 101, 108, 1.76, 7)
        place(.flower, 62, 86, 0.88, -4, .coral)
        place(.tree, 141, 94, 0.94)
        place(.notebook, 124, 146, 0.84, 11)
    }

    func stargazing() {
        wash(.night)
        box(.green, 29, 160, 141, 8, 4); box(.teal, 91, 53, 12, 112, 4)
        place(.ball, 61, 129, 0.88)
        place(.lamp, 50, 71, 0.79, 5)
        place(.star, 138, 47, 0.7)
        place(.telescope, 140, 121, 1.12)
    }
}
