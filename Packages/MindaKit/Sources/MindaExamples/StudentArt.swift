import CoreGraphics

// Small, reusable pieces of the illustrated scenes. Coordinates are relative
// to the centre of an 80-point square, before rotation and scaling.
enum Cutout {
    case calendar, notebook, pages, speech, camera, photo, cap, trophy, clock, pencil, bag, coin, ticket
    case school, house, tree, bus, people, badge, person, crown, dagger, hand, money, tag, calc, shop, medal
    case laptop, phone, browser, play, code, mic, mute, mixer, audio, atom, globe, cloud, sun, star, moon, planet
    case fish, net, flower, telescope, ball, eye, desk, tray, speaker, shirt, heart, lock, pen, robot, letter
    case drum, film, music, panel, caseDesk, suitcase, pad, box, car, book, vote, game, route, lamp, dial
}

extension PaperStudio {
    func wash(_ tone: Pigment, _ x: CGFloat = 100, _ y: CGFloat = 100, _ radius: CGFloat = 75) {
        disc(tone, x, y, radius)
        fade(0.28) { disc(.milk, x - radius * 0.11, y - radius * 0.12, radius * 0.82) }
        glint(x - radius * 0.92, y - radius * 0.69, 8, .sun)
        glint(x + radius * 0.91, y - radius * 0.54, 5, .coral)
    }

    func place(
        _ type: Cutout, _ x: CGFloat, _ y: CGFloat, _ scale: CGFloat = 1, _ angle: CGFloat = 0,
        _ ink: Pigment = .teal
    ) {
        at(x, y, angle, scale) { piece(type, ink) }
    }

    func piece(_ type: Cutout, _ ink: Pigment) {
        switch type {
        case .calendar, .notebook, .book, .pages:
            box(.night, -33, -34, 66, 74, 6)
            box(ink, -33, -36, 66, 72, 6)
            box(.milk, -27, -29, 56, 62, 3)
            if type == .calendar {
                box(.coral, -33, -36, 66, 19, 5)
                for x: CGFloat in [-19, 19] { line(.night, 5, x, -40, x, -30) }
                for i in 0..<12 {
                    let x = CGFloat(i % 4) * 13 - 20, y = CGFloat(i / 4) * 13 - 6
                    if i == 6 { disc(.coral, x, y, 6) } else { box(.teal, x - 4, y - 3, 8, 7, 1) }
                }
            } else {
                if type == .pages {
                    box(.sky, -22, -23, 46, 25, 2); disc(.sun, 10, -15, 6);
                    cut(.sea, -22, 2, .l(-4, -16), .l(8, -6), .l(15, -12), .l(24, 2))
                }
                for i in 0..<(type == .pages ? 3 : 6) {
                    let y = CGFloat(24 - i * 8)
                    line(i == 1 ? .coral : .ink, 2.6, -18, y, i == 0 ? 6 : 21, y)
                }
                if type == .notebook {
                    for y: CGFloat in [-22, -8, 6, 20] { line(.ink, 4, -36, y, -25, y) }
                } else {
                    cut(.coral, 9, -33, .l(19, -33), .l(19, -12), .l(14, -16), .l(9, -12))
                }
            }
        case .speech:
            cut(ink, -22, 10, .l(-29, 35), .l(0, 15))
            box(ink, -38, -28, 76, 50, 18)
            for x: CGFloat in [-16, 0, 16] { disc(.milk, x, -3, 5) }
        case .camera:
            box(.night, -20, -30, 36, 14, 5)
            box(.ink, -40, -23, 80, 52, 8)
            box(ink, -40, -18, 80, 17, 3)
            disc(.milk, 3, 4, 23); disc(.night, 3, 4, 19); disc(.sea, 3, 4, 13)
            disc(.ice, 9, -1, 5); disc(.coral, -30, -12, 4)
        case .photo:
            box(.ink, -36, -31, 72, 67, 2); box(.milk, -36, -34, 72, 67, 2); box(.sky, -30, -28, 60, 48)
            disc(.sun, 16, -16, 9); cut(.green, -30, 20, .l(-8, -12), .l(7, 5), .l(18, -6), .l(30, 20))
        case .cap:
            box(.ink, -26, -10, 52, 34, 7)
            cut(.night, -43, -10, .l(0, -30), .l(43, -10), .l(0, 9))
            draw(.sun, 4, 0, -10, .l(31, -2), .l(31, 25)); disc(.sun, 31, 27, 6)
        case .trophy:
            for x: CGFloat in [-23, 23] { ring(.ochre, 6, x, -14, 14) }
            box(.ochre, -5, -4, 10, 33); box(.ink, -24, 24, 48, 12, 3); box(.sun, -13, 26, 26, 6)
            cut(.sun, -27, -35, .l(27, -35), .q(27, 13, 0, 15), .q(-27, 13, -27, -35))
            glint(0, -14, 12, .milk)
        case .clock, .dial:
            disc(.ink, 0, 1, 39); disc(.milk, 0, -1, 34)
            for i in 0..<12 { at(0, 0, CGFloat(i * 30)) { line(.teal, 3, 0, -29, 0, -25) } }
            if type == .dial { arc(.coral, 7, 0, 0, 30, 210, 320) }
            draw(.ink, 5, 0, -19, .l(0, 0), .l(15, 9)); line(.coral, 3, 0, 0, 20, -20); disc(.coral, 0, 0, 5)
        case .pen, .pencil:
            box(.ink, -10, -36, 20, 62, 2); box(.sun, -9, -36, 17, 57, 2); line(.milk, 3, -4, -25, -4, 19)
            box(.coral, -10, -40, 20, 13, 2); box(.teal, -10, -30, 20, 5)
            cut(.sand, -10, 21, .l(10, 21), .l(0, 41)); cut(.night, -4, 33, .l(4, 33), .l(0, 41))
        case .bag, .suitcase:
            ring(.ink, 6, 0, -21, 15)
            box(.ink, -35, -19, 70, 55, 6); box(ink, -35, -23, 70, 55, 6)
            for x: CGFloat in [-21, 21] { line(.ochre, 6, x, -23, x, 32) }
            if type == .suitcase {
                box(.milk, -13, -8, 26, 18, 2); disc(.coral, 0, 1, 6)
            } else {
                glint(0, 4, 13, .sun)
            }
        case .coin, .medal, .badge:
            if type != .coin {
                cut(.coral, -24, 34, .l(-14, -20), .l(4, -12), .l(-7, 41), .l(-13, 32))
                cut(.brick, 24, 34, .l(14, -20), .l(-4, -12), .l(7, 41), .l(13, 32))
            }
            let y: CGFloat = type == .coin ? 0 : -7, r: CGFloat = type == .coin ? 36 : 29
            disc(.ochre, 0, y + 4, r); disc(.sun, 0, y, r); ring(.milk, 3, 0, y, r - 6);
            glint(0, y, 16, type == .badge ? ink : .ochre)
        case .ticket, .money, .tag:
            box(.ink, -40, -22, 80, 48, 4); box(ink, -40, -25, 80, 48, 4); box(.milk, -34, -19, 68, 36, 3)
            if type == .tag {
                disc(.night, -23, 0, 5); for x: CGFloat in [0, 6, 14, 19, 24] { line(.ink, 3, x, -12, x, 11) }
            } else if type == .ticket {
                glint(-10, 0, 15, .coral); for y: CGFloat in [-16, -8, 0, 8, 16] { disc(.night, 17, y, 2) }
            } else {
                disc(.jade, 0, -1, 14); disc(.sun, 0, -1, 8);
                for x: CGFloat in [-25, 25] { line(ink, 3, x, -9, x, 9) }
            }
        case .school, .house, .shop:
            box(.milk, -32, -14, 64, 44)
            box(.ink, -38, 27, 76, 7, 2)
            for x: CGFloat in [-24, -14, 14, 24] { box(.sea, x - 3, -5, 6, 17) }
            box(ink, -8, 2, 16, 25, 1)
            cut(type == .school ? .ink : .coral, -41, -12, .l(0, -37), .l(41, -12))
            if type == .school { disc(.milk, 0, -22, 6); line(.ink, 2, 0, -22, 0, -26) }
            if type == .shop {
                for i in 0..<8 { box(i % 2 == 0 ? .coral : .sand, CGFloat(i * 10 - 40), -16, 10, 15, 3) }
            }
        case .tree, .flower:
            line(.umber, 7, 0, -8, 0, 36)
            if type == .tree {
                for x: CGFloat in [-15, 15, 0] { disc(x == 0 ? .leaf : ink, x, x == 0 ? -18 : -4, 20) }
            } else {
                for i in 0..<6 { at(0, -10, CGFloat(i * 60)) { oval(ink, 0, -15, 10, 15) } };
                disc(.sun, 0, -10, 12)
            }
            leaf(0, 30, -50, 24, .green); leaf(0, 30, 50, 24, .leaf)
        case .bus, .car:
            box(.night, -41, -5, 82, 24, 6)
            box(ink, -41, type == .bus ? -27 : -10, 82, type == .bus ? 42 : 25, 6)
            if type == .car { box(ink, -26, -26, 49, 30, 9) }
            for x: CGFloat in type == .bus ? [-29, -10, 9, 28] : [-12, 8] {
                box(.ink, x - 8, -21, 16, 14, 3); line(.sky, 3, x - 5, -9, x + 1, -18)
            }
            for x: CGFloat in [-25, 25] { disc(.night, x, 18, 10); disc(.ice, x, 18, 5) }
            box(.milk, 34, 2, 7, 7, 2)
        case .people:
            place(.person, -24, 3, 0.56, -8, .coral); place(.person, 24, 3, 0.56, 8, .denim);
            place(.person, 0, 5, 0.86, 0, ink)
        case .person:
            box(ink, -30, 4, 60, 33, 15); disc(.night, 0, -12, 24); disc(.sand, 0, -10, 20)
            cut(.night, -22, -12, .q(-21, -40, 3, -36), .q(25, -31, 21, -10), .l(6, -24), .q(0, -15, -22, -12))
            for x: CGFloat in [-8, 8] { disc(.night, x, -9, 2) }
            arc(.umber, 2, 0, -5, 7, 28, 152)
            cut(.milk, -13, 8, .l(0, 20), .l(13, 8))
        case .crown:
            cut(.sun, -38, -27, .l(-17, -9), .l(0, -37), .l(17, -9), .l(38, -27), .l(29, 22), .l(-29, 22))
            box(.ochre, -30, 17, 60, 10, 3); disc(.coral, 0, 0, 8); glint(0, -1, 4, .milk)
        case .dagger:
            cut(.ink, -11, -8, .l(11, -8), .l(0, 41)); line(.umber, 8, 0, -36, 0, -8);
            line(.ochre, 7, -16, -10, 16, -10)
        case .hand:
            disc(.brick, 0, 8, 20)
            for i in 0..<5 { at(0, 8, CGFloat(i * 25 - 53)) { line(.brick, 8, 0, -8, 0, i == 0 ? -29 : -39) } }
        case .calc, .phone, .pad:
            box(.night, -25, -40, 50, 80, 8); box(ink, -22, -36, 44, 67, 6)
            if type == .calc {
                box(.ice, -18, -30, 36, 15, 2)
                for i in 0..<16 {
                    box(i == 15 ? .coral : .milk, CGFloat(i % 4 * 10 - 18), CGFloat(i / 4 * 10 - 10), 7, 7, 2)
                }
            } else {
                box(.ice, -20, -29, 40, 54, 3); disc(.milk, 0, 35, 2); line(.milk, 2, -6, -33, 6, -33);
                place(type == .pad ? .lock : .play, 0, 0, 0.4)
            }
        case .laptop, .browser:
            box(.night, -37, -30, 74, 55, 5); box(.ice, -32, -25, 64, 45, 2)
            if type == .laptop {
                box(.slate, -43, 24, 86, 8, 4); box(.milk, -10, 24, 20, 3, 1)
            } else {
                box(ink, -33, -26, 66, 10); for x: CGFloat in [-27, -20, -13] { disc(.sun, x, -21, 2) };
                box(.sky, -26, -10, 21, 23); for y: CGFloat in [-7, 1, 9] { line(.ink, 3, 1, y, 25, y) }
            }
        case .play:
            disc(.coral, 0, 0, 36); cut(.milk, -10, -19, .l(20, 0), .l(-10, 19))
        case .code:
            draw(.teal, 7, -15, -16, .l(-33, 0), .l(-15, 16)); draw(.teal, 7, 15, -16, .l(33, 0), .l(15, 16));
            line(.coral, 6, 7, -22, -7, 22)
        case .mic:
            box(.ink, -15, -38, 30, 49, 15); for y: CGFloat in [-27, -18, -9] { line(.sky, 3, -10, y, 10, y) }
            arc(ink, 6, 0, -4, 23, 0, 180); line(.ink, 6, 0, 19, 0, 34); line(.ink, 6, -16, 35, 16, 35)
        case .audio, .mute, .speaker:
            cut(.ink, -34, -11, .l(-22, -11), .l(0, -30), .l(0, 30), .l(-22, 11), .l(-34, 11))
            if type == .mute {
                line(.coral, 7, 10, -12, 32, 12); line(.coral, 7, 10, 12, 32, -12)
            } else {
                for r: CGFloat in [16, 29] { arc(ink, 5, 2, 0, r, -48, 48) }
            }
        case .mixer:
            box(.ink, -38, -32, 76, 64, 7)
            for i in 0..<4 {
                let x = CGFloat(i * 17 - 26); line(.ice, 3, x, -21, x, 21);
                box(i == 1 ? .coral : .sun, x - 6, CGFloat((i * 17) % 32 - 20), 12, 8, 2)
            }
        case .atom:
            for i in 0..<3 {
                at(0, 0, CGFloat(i * 60)) {
                    oval(.sea, 0, 0, 40, 12); oval(.ice, 0, 0, 36, 9); disc(.coral, 34, 4, 5)
                }
            }
            disc(.sun, 0, 0, 12)
        case .globe, .planet:
            disc(.sea, 0, 0, 36)
            cropOval(0, 0, 36, 36) {
                if type == .globe {
                    cut(.leaf, -36, -5, .l(-14, -33), .l(-3, -18), .l(-12, -9), .l(-1, 6), .l(-16, 23), .l(-22, 3))
                    cut(.pear, 3, -20, .l(34, -29), .l(40, 4), .l(20, -3), .l(8, 14), .l(6, -6))
                    disc(.green, 22, 23, 9)
                } else {
                    for i in -2...2 {
                        line(i % 2 == 0 ? .sky : .iris, 9, -40, CGFloat(14 * i - 7), 40, CGFloat(14 * i + 7))
                    }
                }
            }
            arc(.ice, 3, 0, 0, 32, 190, 250)
        case .cloud: puff(0, 7, 1.22, .milk); for x: CGFloat in [-19, 0, 19] { line(.denim, 4, x, 16, x - 6, 29) }
        case .sun, .star:
            for i in 0..<10 { at(0, 0, CGFloat(i * 36)) { line(.ochre, 4, 0, -31, 0, -38) } }
            disc(.sun, 0, 0, 27); glint(-8, -8, 10, .milk)
        case .moon: disc(.sun, 0, 0, 36); disc(ink, 12, -10, 29); glint(15, -9, 9, .milk)
        case .fish:
            cut(ink, -17, 0, .l(-38, -20), .l(-38, 20)); oval(ink, 5, 0, 28, 18); disc(.milk, 18, -4, 6);
            disc(.night, 19, -4, 3); arc(.milk, 3, 8, 0, 13, 100, 260)
        case .net:
            line(.umber, 6, -37, 36, 4, -5)
            oval(.frost, 6, -10, 29, 22)
            for x: CGFloat in [-12, 0, 12] { line(.teal, 2, x, -25, x + 14, 6); line(.teal, 2, x, 6, x + 14, -25) }
            arc(.ink, 5, 6, -10, 28, 0, 359)
        case .telescope:
            line(.night, 5, 0, 1, -20, 35); line(.night, 5, 0, 1, 20, 35)
            at(0, -6, -22) {
                box(.ink, -38, -6, 72, 12, 2); box(ink, -17, -15, 49, 30, 3); box(.night, 27, -19, 8, 38, 2)
            }
        case .ball:
            disc(.milk, 0, 0, 36); ring(.night, 3, 0, 0, 36); disc(.ink, 0, 0, 12)
            for i in 0..<5 {
                at(0, 0, CGFloat(i * 72)) {
                    line(.ink, 2, 0, 0, 0, -29); disc(.ink, 0, -27, 8)
                }
            }
        case .eye:
            cut(.milk, -42, 0, .q(0, -52, 42, 0), .q(0, 52, -42, 0)); disc(.teal, 0, 0, 20);
            disc(.night, 0, 0, 11); disc(.milk, 5, -5, 4)
        case .caseDesk, .desk:
            for x: CGFloat in [-28, 28] { line(.ink, 6, x, -5, x, 31) }
            box(.wood, -40, -12, 80, 12, 3); box(ink, 0, 0, 30, 17, 2); line(.milk, 2, 10, 8, 20, 8)
        case .tray:
            box(ink, -40, -27, 80, 54, 6); disc(.milk, -14, 0, 21); disc(.sand, -14, 0, 15);
            disc(.coral, 21, -10, 9); disc(.leaf, 21, 10, 9)
        case .shirt:
            cut(
                ink, -40, -12, .l(-25, -29), .l(-10, -33), .q(0, -15, 10, -33), .l(25, -29), .l(40, -12),
                .l(28, 0), .l(22, -6), .l(22, 36), .l(-22, 36), .l(-22, -6), .l(-28, 0))
            box(.sun, 6, -7, 12, 12, 2)
        case .heart: cut(ink, 0, 34, .c(-70, -14, -22, -50, 0, -22), .c(22, -50, 70, -14, 0, 34))
        case .lock:
            ring(.ink, 8, 0, -12, 21); box(ink, -28, -7, 56, 40, 6); disc(.milk, 0, 9, 7);
            line(.milk, 5, 0, 12, 0, 23)
        case .robot:
            line(.ink, 6, 0, -23, 0, -35); disc(.coral, 0, -35, 6); box(ink, -36, -22, 72, 52, 12);
            box(.night, -28, -13, 56, 26, 6)
            for x: CGFloat in [-15, 15] { disc(.sun, x, 0, 6) }; line(.milk, 4, -10, 22, 10, 22)
        case .letter:
            box(.ink, -39, -24, 78, 52, 4); box(ink, -37, -24, 74, 48, 4)
            cut(.milk, -37, -24, .l(37, -24), .l(0, 6)); disc(.coral, 0, 4, 7)
        case .film:
            disc(.ink, 0, 0, 38); for i in 0..<5 { at(0, 0, CGFloat(i * 72)) { disc(.milk, 0, -21, 10) } };
            disc(.sun, 0, 0, 5)
        case .music:
            draw(ink, 8, -15, 22, .l(-15, -23), .l(26, -33), .l(26, 14)); oval(ink, -24, 24, 14, 10);
            oval(ink, 17, 16, 14, 10)
        case .drum:
            box(.coral, -33, -16, 66, 42, 5); oval(.milk, 0, -15, 33, 13); line(.ink, 4, -30, -39, 4, -9);
            line(.ink, 4, 32, -36, 12, -12)
        case .panel:
            box(.ink, -38, -28, 76, 56, 4)
            for i in 0..<12 { box(.sky, CGFloat(i % 4 * 18 - 34), CGFloat(i / 4 * 17 - 24), 15, 14, 1) }
        case .box, .vote:
            box(.wood, -33, -10, 66, 42, 4); box(.sun, -37, -16, 74, 16, 3); line(.ink, 4, -20, -9, 20, -9)
            if type == .vote { box(.milk, -19, -38, 38, 29); draw(.teal, 5, -9, -23, .l(-3, -17), .l(10, -31)) }
        case .game:
            box(ink, -39, -21, 78, 44, 16); line(.milk, 6, -26, 0, -9, 0); line(.milk, 6, -18, -9, -18, 9);
            disc(.sun, 15, 4, 5); disc(.coral, 25, -5, 5)
        case .route:
            cut(
                .frost, -39, -26, .l(-13, -35), .l(13, -26), .l(39, -35), .l(39, 26), .l(13, 35), .l(-13, 26),
                .l(-39, 35))
            line(.teal, 2, -13, -35, -13, 26); line(.teal, 2, 13, -26, 13, 35)
            draw(.coral, 5, -30, 18, .l(-6, 7), .l(-3, -14), .l(25, -19)); disc(.night, 25, -19, 5)
        case .lamp:
            draw(.night, 6, -8, 31, .l(-27, -9), .l(2, -29), .l(15, -16)); line(.ink, 7, -30, 34, 7, 34);
            disc(.sun, 22, 0, 10)
            cut(ink, -2, -2, .l(9, -27), .l(23, -27), .l(39, -2))
        }
    }
}
