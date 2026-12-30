import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// All viewports share the immutable model geometry. Labels are shaped lazily
/// after visibility checks and reused as the camera moves.
public final class SpaceScene {
    public let file: MapFile
    public let layout: SpaceLayout
    public let surface: SpaceRenderer?
    public let fallbackReason: String?
    private let titles: SpaceTitles
    public init(_ file: MapFile, gpu: Bool = true) throws {
        self.file = file
        let layout = try SpaceLayout(file.map)
        self.layout = layout
        self.titles = SpaceTitles(file)
        do {
            if gpu {
                self.surface = try SpaceRenderer(SpaceMesh(file.map, layout: layout))
            } else {
                self.surface = nil
            }
            self.fallbackReason = nil
        } catch is CancellationError { throw CancellationError() } catch {
            self.surface = nil
            self.fallbackReason = error.localizedDescription
        }
    }

    public func project(
        _ lens: Perspective, selected: Set<IdeaID> = [], including ids: Set<IdeaID>? = nil,
        titles style: SpatialLabels? = nil, focus: Set<IdeaID> = []
    ) -> SpaceFrame {
        let mode = style ?? file.map.space.labels
        var states = [UInt8](repeating: 1, count: layout.nodes.count)
        if let ids {
            states = [UInt8](repeating: 0, count: states.count)
            for key in ids { if let i = layout.slots[key] { states[i] = 1 } }
        }
        for key in selected { if let i = layout.slots[key], states[i] == 1 { states[i] = 2 } }
        let labels = titles.place(in: layout, lens: lens, visible: states, mode: mode, focused: focus)
        return SpaceFrame(layout: layout, lens: lens, visibility: states, including: ids, labels: labels)
    }

    public func draw(
        in cg: CGContext, lens: Perspective, sky: SkyTheme? = nil, selected: Set<IdeaID> = [],
        including ids: Set<IdeaID>? = nil, focus: Set<IdeaID> = [], scale: CGFloat = 1,
        transparent: Bool = false
    ) throws {
        try Task.checkCancellation()
        let theme = sky ?? file.map.space.sky
        let drawing = project(lens, selected: selected, including: ids, focus: focus)
        cg.saveGState()
        defer { cg.restoreGState() }
        let area = CGRect(origin: .zero, size: lens.size)
        cg.clip(to: area)
        if let surface {
            let image = try surface.image(
                lens: lens, sky: theme, visibility: drawing.visibility,
                transparent: transparent, scale: scale)
            Graphic.picture(image, area, 0).draw(in: cg)
        } else {
            drawing.drawAlternative(in: cg, sky: theme, transparent: transparent)
        }
        drawing.drawLabels(in: cg)
    }
    public func image(
        lens: Perspective, sky: SkyTheme? = nil, selected: Set<IdeaID> = [],
        including ids: Set<IdeaID>? = nil
    ) throws -> CGImage {
        let size = lens.size
        guard size.width >= 1, size.height >= 1, size.width <= 8192, size.height <= 8192,
            size.width * size.height <= 24_000_000,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let cg = CGContext(
                data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        cg.translateBy(x: 0, y: size.height)
        cg.scaleBy(x: 1, y: -1)
        try draw(in: cg, lens: lens, sky: sky, selected: selected, including: ids)
        guard let out = cg.makeImage() else { throw MapError.invalidFile }
        return out
    }
}

public struct SpaceFrame {
    public let layout: SpaceLayout
    public let lens: Perspective
    public let visibility: [UInt8]
    let including: Set<IdeaID>?
    public let labels: [SpaceLabel]

    public func hit(_ point: CGPoint) -> IdeaID? {
        labels.first(where: { $0.frame.contains(point) })?.key
            ?? layout.hit(point, lens: lens, including: including)
    }

    public func drawLabels(in cg: CGContext, highContrast: Bool = false, translucent: Bool = true) {
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.clip(to: CGRect(origin: .zero, size: lens.size))
        cg.setLineCap(.round)
        for label in labels {
            cg.setLineWidth(highContrast ? 2 : 1)
            cg.setStrokeColor(label.ink)
            cg.move(to: label.pin)
            cg.addLine(to: label.frame.center)
            cg.strokePath()
        }
        for label in labels { label.draw(in: cg, highContrast: highContrast, translucent: translucent) }
    }

    /// Keep picking, depth ordering and navigation when Metal is unavailable.
    public func drawAlternative(in cg: CGContext, sky: SkyTheme, transparent: Bool = false) {
        let area = CGRect(origin: .zero, size: lens.size)
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.clip(to: area)
        let tone = SpaceSky(sky)
        func color(_ source: Ink) -> CGColor {
            let rgb = spaceRGB(source)
            return CGColor(srgbRed: CGFloat(rgb.x), green: CGFloat(rgb.y), blue: CGFloat(rgb.z), alpha: 1)
        }
        if !transparent {
            let colors = [color(tone.high), color(tone.mid), color(tone.low)]
            if let background = CGGradient(
                colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)
            {
                cg.drawLinearGradient(background, start: .zero, end: CGPoint(x: 0, y: area.height), options: [])
            }
        }
        cg.setLineCap(.round)
        for rail in layout.rails where visibility[rail.to] > 0 && (!rail.isLink || visibility[rail.from] > 0) {
            cg.setStrokeColor(.mapColor(rail.ink))
            var before: ProjectedPoint?
            for (n, p) in rail.path.enumerated() {
                let v = lens.project(p)
                if let a = before, let b = v {
                    let f = Float(n) / Float(rail.path.count - 1)
                    cg.setLineWidth(
                        max(1, min(128, b.scale * CGFloat(rail.start + (rail.end - rail.start) * f) * 2)))
                    cg.move(to: a.point); cg.addLine(to: b.point); cg.strokePath()
                }
                before = v
            }
        }
        let nodes = layout.nodes.enumerated().compactMap { (i, node) -> (Int, ProjectedPoint)? in
            guard visibility[i] > 0, let loc = lens.project(node.center) else { return nil }
            return (i, loc)
        }.sorted { $0.1.depth > $1.1.depth }
        for (i, site) in nodes {
            let radius = max(2, min(512, site.scale * CGFloat(layout.nodes[i].radius)))
            let box = CGRect(center: site.point, size: CGSize(width: radius * 2, height: radius * 2))
            guard area.intersects(box) else { continue }
            cg.setFillColor(.mapColor(visibility[i] == 2 ? "#F09B26" : "#215D84"))
            cg.fillEllipse(in: box)
            cg.setLineWidth(1)
            cg.setStrokeColor(.mapColor("#FFFFFF"))
            cg.strokeEllipse(in: box)
        }
    }
}
