import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

extension DiagramPainter {
    private func surface(_ idea: Idea, _ node: DiagramNode, _ accent: String) -> CGColor {
        if isBoard, let fill = idea.diagram.fill { return .mapColor(fill) }
        let ink = CGColor.mapColor(accent)
        switch node.shape {
        case .card: return options.business ? .mapColor("#FFFFFF") : ink.tint(0.72)
        case .row, .report: return .mapColor("#FFFFFF")
        case .group, .list: return ink.tint(0.88)
        case .packed: return ink.tint(min(0.94, 0.80 + CGFloat(node.depth) * 0.04))
        case .circle: return node.depth == 0 ? .mapColor("#16394A") : ink.tint(layout.kind == .web ? 0.82 : 0.61)
        case .wedge: return ink.tint(min(0.88, 0.18 + CGFloat(node.depth - 1) * 0.24))
        }
    }

    func paint(_ idea: Idea, _ node: DiagramNode, _ body: CGPath, _ accent: String) {
        let fill = surface(idea, node, accent)
        let frame = node.frame
        let ink = CGColor.mapColor(isBoard ? idea.diagram.fill ?? accent : accent)
        switch node.shape {
        case .wedge:
            layers.append(.shape(body, fill, .mapColor("#FFFFFF"), 2.5))
        case .packed, .circle:
            layers.append(.shape(body, fill, ink, 2.4))
        case .list, .group:
            layers.append(.shape(body, fill, ink.copy(alpha: 0.60), 1.6))
        case .report, .row, .card:
            var shift = CGAffineTransform(translationX: 0, y: node.shape == .row ? 1 : 3)
            if let shadow = body.copy(using: &shift) {
                layers.append(.shape(shadow, .mapColor("#16394A", alpha: 0.12)))
            }
            layers.append(.shape(body, fill, ink.copy(alpha: 0.38), 1.1))
            if node.shape == .report || (node.shape == .card && options.business) {
                let stripe = CGRect(x: frame.minX + 5, y: frame.minY + 9, width: 4, height: frame.height - 18)
                layers.append(
                    .shape(CGPath(roundedRect: stripe, cornerWidth: 2, cornerHeight: 2, transform: nil), ink))
            }
            if isBoard, !options.business, node.shape == .card {
                let crease = [
                    CGPoint(x: frame.maxX - 18, y: frame.maxY), CGPoint(x: frame.maxX, y: frame.maxY - 18),
                    CGPoint(x: frame.maxX - 18, y: frame.maxY - 18),
                ]
                layers.append(.shape(.path(crease, close: true), ink.copy(alpha: 0.33) ?? ink))
            }
        }
    }

    func label(_ idea: Idea, _ node: DiagramNode, _ accent: String) {
        let level = node.depth
        let fill = surface(idea, node, accent)
        let foreground = fill.readableInk
        var style = IdeaStyle()
        style.bold =
            level == 0 || node.shape == .packed || node.shape == .group || node.shape == .list
            || node.shape == .report
        style.fontSize = level == 0 ? 24 : node.shape == .wedge ? 16 : node.shape == .row ? 15 : 18
        if node.shape == .packed { style.fontSize = min(38, max(18, node.title.height * 0.72)) }
        if (layout.kind == .web && !options.webFitText) || (layout.kind == .groups && !options.groupFitText) {
            style.fontSize = 16
        }
        if isBoard {
            style.fontFamily = idea.diagram.typeface ?? ""
            style.fontSize = idea.diagram.pointSize ?? style.fontSize
            style.bold = idea.diagram.bold ?? style.bold
            style.italic = idea.diagram.italic ?? false
            if node.shape == .row { style.alignment = "left" }
        }
        var title = node.title
        var caption = node.subtitle
        if (node.shape == .packed || node.shape == .group || node.shape == .list), disclosureNeeded(idea) {
            title.size.width = max(5, title.size.width - 24)
        }
        if node.shape != .wedge,
            let image = media(idea)
        {
            let target: CGRect
            if node.shape == .packed || node.shape == .group || node.shape == .list || node.shape == .report
                || node.shape == .row
            {
                let w: CGFloat = node.shape == .report ? 51 : min(33, max(18, title.height))
                target = CGRect(
                    x: title.minX, y: node.shape == .report ? node.frame.midY - w / 2 : title.midY - w / 2,
                    width: w, height: w)
                title.origin.x += w + 5
                title.size.width -= w + 5
                caption = caption.map { CGRect(x: title.minX, y: $0.minY, width: title.width, height: $0.height) }
            } else {
                let side = min(node.frame.height * 0.42, node.frame.width * 0.54)
                target = CGRect(
                    x: node.center.x - side / 2, y: node.center.y - side * 0.86, width: side, height: side)
                title.origin.y = target.maxY
                title.size.height = node.frame.height * 0.30
            }
            let frame = MapImage.fit(CGSize(width: image.width, height: image.height), in: target)
            pictures[idea.id] = frame
            layers.append(.picture(image, frame, 0))
        }
        let color = isBoard ? idea.diagram.textColor.map { CGColor.mapColor($0) } ?? foreground : foreground
        let text = String(idea.title.prefix(1024))
        // Measure short group headings before wrapping them. A small
        // reduction can avoid scaling two wrapped lines to half height.
        if node.shape == .packed, !text.isEmpty {
            let span = writer.measured(text, style: style).width
            let single = style.fontSize * (title.width - 8) / max(1, span)
            if single >= 12 { style.fontSize = min(style.fontSize, single) }
        }
        if title.height >= 11 {
            var stamps = [GlyphImage]()
            var glyphs = writer.box(text, style: style, rect: title) { stamps.append($0) }
            if let sector = node.sector {
                let angle = sector.midAngle + (cos(sector.midAngle) < 0 ? .pi : 0)
                var transform = CGAffineTransform(translationX: title.midX, y: title.midY).rotated(by: angle)
                    .translatedBy(x: -title.midX, y: -title.midY)
                glyphs = glyphs.copy(using: &transform) ?? glyphs
                stamps = stamps.map { $0.placed(transform) }
            }
            if !glyphs.isEmpty {
                labels[idea.id] = glyphs.boundingBoxOfPath
                layers.append(.shape(glyphs, color))
            }
            for stamp in stamps {
                let mark = stamp.graphic
                labels[idea.id] = (labels[idea.id] ?? .null).union(mark.bounds)
                layers.append(mark)
            }
        }
        if let caption {
            var detail = IdeaStyle()
            detail.fontSize = 13
            let path = writer.box(String(idea.diagram.subtitle.prefix(512)), style: detail, rect: caption) {
                [self] stamp in
                layers.append(stamp.graphic)
            }
            layers.append(.shape(path, .mapColor("#516572")))
        }
    }

    private func media(_ idea: Idea) -> CGImage? {
        if layout.kind == .radial || (layout.kind == .web && !options.webImages)
            || (layout.kind == .groups && !options.groupImages)
        {
            return nil
        }
        if let key = idea.imageKey ?? art[idea.id], let data = file.resources[key] {
            if let prior = assets[key] { return prior }
            let image = MapImage.decode(data, longestSide: 400, legacy: key.hasPrefix("data/"))
            assets[key] = image
            return image
        }
        if let icon = idea.icons.first, file.map.theme.showIcons {
            if let prior = assets["marker:" + icon] { return prior }
            let image: CGImage?
            if let key = Idea.customIconKey(icon) {
                image = file.resources[key].flatMap { MapImage.decode($0, longestSide: 200) }
            } else if icon.hasPrefix("emoji:") {
                image = MapImage.emoji(String(icon.dropFirst(6)))
            } else {
                image = MapMarker(key: icon)?.image(side: 140)
            }
            assets["marker:" + icon] = image
            return image
        }
        return nil
    }

    private func disclosureNeeded(_ idea: Idea) -> Bool { layout.index.children[idea.id] != nil }

    func disclosure(_ idea: Idea, _ node: DiagramNode, _ accent: String) {
        if node.sector != nil && !idea.collapsed { return }
        let center: CGPoint
        switch node.shape {
        case .packed, .group, .list:
            center = CGPoint(x: node.title.maxX - 6, y: node.title.midY)
        case .circle:
            if layout.kind == .radial {
                center = CGPoint(x: node.center.x, y: node.frame.maxY - 21)
            } else {
                let n = node.frame.width * 0.354
                center = CGPoint(x: node.center.x + n, y: node.center.y + n)
            }
        case .wedge:
            guard let arc = node.sector else { return }
            center = arc.point(angle: arc.midAngle, radius: arc.outer - 12)
        default: center = CGPoint(x: node.frame.midX, y: node.frame.maxY)
        }
        let box = CGRect(center: center, size: CGSize(width: 20, height: 20))
        disclosures[idea.id] = box
        extra = extra.union(box)
        layers.append(.shape(CGPath(ellipseIn: box, transform: nil), .mapColor("#FFFFFF"), .mapColor(accent), 1.5))
        var symbol = [CGPoint(x: center.x - 4, y: center.y), CGPoint(x: center.x + 4, y: center.y)]
        layers.append(.line(.path(symbol), .mapColor("#203E54"), 1.8, false))
        if idea.collapsed {
            symbol = [CGPoint(x: center.x, y: center.y - 4), CGPoint(x: center.x, y: center.y + 4)]
            layers.append(.line(.path(symbol), .mapColor("#203E54"), 1.8, false))
        }
    }
}

private extension CGColor {
    func tint(_ value: CGFloat) -> CGColor {
        guard let c = components, c.count >= 3 else { return self }
        let m = min(1, max(0, value))
        return CGColor(srgbRed: c[0] * (1 - m) + m, green: c[1] * (1 - m) + m, blue: c[2] * (1 - m) + m, alpha: 1)
    }
    var readableInk: CGColor {
        guard let c = components, c.count >= 3 else { return .mapColor("#152D3A") }
        func linear(_ v: CGFloat) -> CGFloat { v < 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        let luminance = 0.2126 * linear(c[0]) + 0.7152 * linear(c[1]) + 0.0722 * linear(c[2])
        if luminance < 0.18 { return .mapColor("#FFFFFF") }
        return .mapColor(luminance < 0.30 ? "#000000" : "#152D3A")
    }
}
