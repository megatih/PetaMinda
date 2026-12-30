import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

struct SpaceTitle {
    let glyphs: CGPath
    let colors: [Graphic]
    let image: CGImage?
    let picture: CGRect
    let size: CGSize
    let ink: CGColor
}

public struct SpaceLabel {
    public let key: IdeaID
    public let frame: CGRect
    let pin: CGPoint
    let title: SpaceTitle
    let emphasized: Bool
    let level: Int
    var ink: CGColor { title.ink }
    func draw(in cg: CGContext, highContrast: Bool, translucent: Bool) {
        cg.saveGState()
        defer { cg.restoreGState() }
        let radius = min(11, frame.height * 0.29)
        let shape = CGPath(roundedRect: frame, cornerWidth: radius, cornerHeight: radius, transform: nil)
        let stroke = highContrast ? CGColor.mapColor("#142033") : ink
        let fill = CGColor.mapColor(
            emphasized ? "#FFF1BE" : "#FFFFFF", alpha: highContrast || !translucent ? 1 : 0.965)
        cg.saveGState()
        if !highContrast {
            cg.setShadow(offset: CGSize(width: 0, height: 1.5), blur: 4, color: CGColor(gray: 0, alpha: 0.16))
        }
        Graphic.shape(shape, fill, stroke, emphasized ? 2.4 : level == 0 || highContrast ? 1.8 : 0.95).draw(in: cg)
        cg.restoreGState()
        let k = frame.width / title.size.width
        cg.translateBy(x: frame.minX, y: frame.minY)
        cg.scaleBy(x: k, y: k)
        if let picture = title.image {
            Graphic.picture(picture, title.picture, 0).draw(in: cg)
        }
        Graphic.shape(title.glyphs, .mapColor(highContrast ? "#000000" : "#112438")).draw(in: cg)
        for glyph in title.colors { glyph.draw(in: cg) }
    }
}

final class SpaceTitles {
    let file: MapFile
    var types = TypeLayout()
    private var pictures = [IdeaID: String]()
    private var store = [IdeaID: SpaceTitle]()
    init(_ file: MapFile) {
        self.file = file
        for item in file.map.pictures {
            if let owner = item.owner, pictures[owner] == nil { pictures[owner] = item.key }
        }
    }
    func title(_ node: SpaceNode) -> SpaceTitle {
        if let stored = store[node.key] { return stored }
        let idea = file.map.ideas[node.slot]
        var image: CGImage?
        if file.map.space.showImages {
            if let key = idea.imageKey ?? pictures[node.key], let data = file.resources[key] {
                image = MapImage.decode(data, longestSide: 160)
            } else if let name = idea.icons.first, let mark = MapMarker(rawValue: name) {
                image = mark.image(side: 72)
            }
        }
        let edge: CGFloat = image == nil ? 0 : node.depth == 0 ? 48 : 32
        var style = IdeaStyle()
        style.fontSize = node.depth == 0 ? 17 : node.depth == 1 ? 14 : 12
        style.bold = node.depth < 2
        let value = idea.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let limited = String(value.prefix(52))
        var text = limited == value ? limited : String(limited.prefix(49)) + "…"
        if text.isEmpty && image == nil { text = "Untitled" }
        if idea.collapsed { text += "  +" }
        let width = types.measured(text, style: style).width
        let wrap = width > 179 || text.contains(where: \.isNewline)
        let box = CGRect(
            x: 4 + edge, y: 0, width: text.isEmpty ? 0 : ceil(min(184, width + 10)),
            height: max(edge + 8, style.fontSize * (wrap ? 2.44 : 1.21) + 10))
        let size = CGSize(width: box.maxX + 4, height: box.height)
        let site = CGRect(x: 4, y: (box.height - edge) / 2, width: edge, height: edge)
        let frame = image.map { MapImage.fit(CGSize(width: $0.width, height: $0.height), in: site) } ?? .zero
        var colors = [Graphic]()
        let glyphs = types.box(text, style: style, rect: box) { colors.append($0.graphic) }
        let title = SpaceTitle(
            glyphs: glyphs, colors: colors, image: image, picture: frame,
            size: size, ink: .mapColor(idea.style.ink))
        if store.count >= 2048 { store.removeAll(keepingCapacity: true); types = TypeLayout() }
        store[node.key] = title
        return title
    }
}

private struct LabelCandidate {
    let index: Int
    let projected: ProjectedPoint
    let rank: Int
}

private struct LabelGrid {
    let side: CGFloat = 72
    private var cells = [Int: [CGRect]]()
    private func bins(_ rect: CGRect) -> (ClosedRange<Int>, ClosedRange<Int>) {
        (
            Int(floor(rect.minX / side))...Int(floor(rect.maxX / side)),
            Int(floor(rect.minY / side))...Int(floor(rect.maxY / side))
        )
    }
    mutating func reserve(_ rect: CGRect) {
        let (xs, ys) = bins(rect)
        for x in xs { for y in ys { cells[x + y * 20000, default: []].append(rect) } }
    }
    func free(_ rect: CGRect) -> Bool {
        let (xs, ys) = bins(rect)
        for x in xs {
            for y in ys {
                if let existing = cells[x + y * 20000], existing.contains(where: { $0.intersects(rect) }) {
                    return false
                }
            }
        }
        return true
    }
}

extension SpaceTitles {
    func place(
        in layout: SpaceLayout, lens: Perspective, visible: [UInt8], mode: SpatialLabels,
        focused: Set<IdeaID>
    ) -> [SpaceLabel] {
        guard mode != .off else { return [] }
        let step = max(0.28, min(1.40, lens.size.height / 505))
        let area = CGRect(origin: .zero, size: lens.size).insetBy(dx: 4, dy: 4)
        guard area.width > 12, area.height > 14 else { return [] }
        var overlaps = [Int: LabelCandidate]()
        for (i, node) in layout.nodes.enumerated() where visible[i] > 0 {
            let chosen = visible[i] == 2 || focused.contains(node.key)
            if !chosen && (mode == .selection || (mode == .main && node.depth > 1)) { continue }
            guard let p = lens.project(node.center), area.contains(p.point) else { continue }

            let rank = chosen ? -1 : node.depth
            let entry = LabelCandidate(index: i, projected: p, rank: rank)
            let slot = Int(p.point.x / (11 * step)) + Int(p.point.y / (11 * step)) * 1_000_000
            if let prior = overlaps[slot] {
                if prior.rank < rank || (prior.rank == rank && prior.projected.depth < p.depth) { continue }
            }
            overlaps[slot] = entry
        }
        let ranked = overlaps.values.sorted {
            if $0.rank != $1.rank { return $0.rank < $1.rank }
            if $0.projected.depth != $1.projected.depth { return $0.projected.depth < $1.projected.depth }
            return $0.index < $1.index
        }
        var result = [SpaceLabel]()
        var grid = LabelGrid()
        // Protect the center of each visible illustration from neighboring
        // labels. A focused idea still gets a title even at extreme zoom.
        var models = LabelGrid()
        for (i, node) in layout.nodes.enumerated() where node.model != nil && visible[i] > 0 {
            guard let at = lens.project(node.objectCenter), area.contains(at.point) else { continue }
            let side = min(210 * step, CGFloat(node.modelSize) * at.scale * 0.65)
            models.reserve(CGRect(center: at.point, size: CGSize(width: side, height: side)))
        }
        let dense = layout.nodes.count > 360
        let budget =
            dense
            ? min(80, max(20, Int(area.width * area.height / (step * step * 4770))))
            : min(450, max(24, Int(area.width * area.height / (step * step * 1350))))
        for candidate in ranked.prefix(min(budget * 3, 900)) {
            if result.count >= budget { break }
            let i = candidate.index
            let node = layout.nodes[i]
            let p = candidate.projected
            let pin = p.point
            if candidate.rank >= 0,
                file.map.ideas[node.slot].title.isEmpty && file.map.ideas[node.slot].imageKey == nil
                    && pictures[node.key] == nil && file.map.ideas[node.slot].icons.isEmpty
            {
                continue
            }
            let dt = title(node)
            let scale = min(step, area.width / dt.size.width, area.height / dt.size.height)
            let w = dt.size.width * scale, h = dt.size.height * scale
            let padding = max(3, 5 * step)
            let radius = min(CGFloat(node.radius) * p.scale * 1.15, area.height * 0.32)
            let sign: CGFloat = node.model != nil || pin.y > area.midY ? 1 : -1
            let dy = (radius + padding + h / 2) * sign,
                dx = (radius + padding + w / 2) * (pin.x < area.midX ? -1 : 1)
            let center = pin.offset(by: CGSize(width: 0, height: dy))
            let options = [
                center, CGPoint(x: pin.x + dx, y: pin.y), CGPoint(x: pin.x, y: pin.y - dy),
                CGPoint(x: pin.x - dx, y: pin.y), CGPoint(x: pin.x + dx, y: pin.y + dy),
                CGPoint(x: pin.x - dx, y: pin.y + dy), CGPoint(x: pin.x + dx, y: pin.y - dy),
                CGPoint(x: pin.x - dx, y: pin.y - dy),
                CGPoint(x: pin.x + dx * 1.65, y: pin.y), CGPoint(x: pin.x - dx * 1.65, y: pin.y),
            ]
            var accepted: CGRect?
            var backup: CGRect?
            for point in options {
                let origin = CGPoint(
                    x: min(area.maxX - w, max(area.minX, point.x - w / 2)),
                    y: min(area.maxY - h, max(area.minY, point.y - h / 2)))
                let rect = CGRect(origin: origin, size: CGSize(width: w, height: h))
                if rect.contains(pin) && candidate.rank > 0 { continue }
                guard grid.free(rect.insetBy(dx: -padding * 0.55, dy: -padding * 0.55)) else { continue }
                if models.free(rect) { accepted = rect; break }
                if candidate.rank <= 0 && backup == nil { backup = rect }
            }
            if let rect = accepted ?? backup {
                grid.reserve(rect.insetBy(dx: -padding * 0.55, dy: -padding * 0.55))
                result.append(
                    SpaceLabel(
                        key: node.key, frame: rect, pin: pin, title: dt,
                        emphasized: visible[i] == 2, level: node.depth))
            }
        }
        return result
    }
}
