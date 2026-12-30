import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// Prepared once for a document revision. Hidden ideas stay hidden. A slide
/// targeting a folded branch opens its ancestors only in this projection.
public struct SlideScene {
    public let renderID = UUID()
    public let deck: SlideDeck
    public let spatial: SpaceScene?
    public let drawing: MapScene
    public let timeline: PlaybackTimeline
    public let file: MapFile
    private let logo: CGImage?
    private let background: CGImage?
    private let all: Set<IdeaID>
    private let included: Set<IdeaID>
    private let firstAppearance: [IdeaID: Int]
    private let regions: [IdeaID: CGRect]

    public init(_ file: MapFile, deck: SlideDeck) throws {
        self.deck = deck
        timeline = try PlaybackTimeline(deck: deck, map: file.map)
        let tree = try file.map.index()
        var initial = [IdeaID: Int]()
        for (index, slide) in deck.slides.enumerated() {
            for key in slide.targets where initial[key] == nil { initial[key] = index }
        }
        let ancestors = tree.ancestors(of: Set(initial.keys))
        var projected = file
        for id in ancestors {
            if let slot = tree.positions[id] { projected.map.ideas[slot].collapsed = false }
        }
        projected.map.hiddenDetails = Set(DetailKind.allCases)
        self.file = projected
        let scene = try MapScene(projected)
        let visible = Set(scene.layout.index.visible)
        self.drawing = scene
        let usesDepth = deck.slides.contains { ($0.style.mode ?? deck.settings.mode) == .spatial }
        self.spatial = usesDepth ? try SpaceScene(projected) : nil
        self.all = visible
        self.firstAppearance = initial.filter { visible.contains($0.key) }
        self.included = Set(firstAppearance.keys)
        var frames = scene.regions
        for image in projected.map.pictures {
            if let id = image.owner, let area = scene.pictureBounds[image.id] {
                frames[id] = (frames[id] ?? .null).union(area)
            }
        }
        regions = frames
        func read(_ key: String?) throws -> CGImage? {
            guard let key else { return nil }
            guard let data = file.resources[key], let picture = MapImage.decode(data) else {
                throw PresentationError.unavailable
            }
            return picture
        }
        logo = try read(deck.settings.logo)
        background = try read(deck.settings.background)
    }

    public func content(at index: Int) -> Set<IdeaID> {
        guard deck.slides.indices.contains(index) else { return [] }
        return subset(for: index) ?? all
    }
    private func subset(for index: Int) -> Set<IdeaID>? {
        let slide = deck.slides[index]
        if slide.overview { return nil }
        switch deck.settings.visibility {
        case .all: return nil
        case .current: return Set(slide.targets).intersection(all)
        case .cumulative: return Set(firstAppearance.compactMap { $0.value <= index ? $0.key : nil })
        case .included: return included
        }
    }

    public func title(at index: Int) -> String {
        guard deck.slides.indices.contains(index) else { return "" }
        return deck.slides[index].title(in: file.map, tree: drawing.layout.index)
    }
    public func notes(at index: Int) -> String {
        guard deck.slides.indices.contains(index) else { return "" }
        let slide = deck.slides[index]
        var notes = [slide.style.notes]
        if deck.settings.useIdeaNotes {
            for key in slide.targets where all.contains(key) {
                if let i = drawing.layout.index.positions[key], let note = file.map.ideas[i].content.note {
                    notes.append(note.text)
                }
            }
        }
        return notes.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
    public func links(at index: Int) -> [MapLink] {
        guard deck.slides.indices.contains(index) else { return [] }
        return deck.slides[index].targets.filter(all.contains).compactMap { drawing.layout.index.positions[$0] }
            .flatMap { file.map.ideas[$0].content.links }.filter { $0.kind != .audio }
    }
    public func mode(at index: Int) -> StageMode {
        guard deck.slides.indices.contains(index) else { return deck.settings.mode }
        return deck.slides[index].style.mode ?? deck.settings.mode
    }
    public func viewpoint(at index: Int, size: CGSize) throws -> SlideViewpoint {
        guard deck.slides.indices.contains(index) else { throw PresentationError.invalidSlide }
        let slide = deck.slides[index]
        var frame = CGRect.null
        for key in slide.targets {
            if let area = regions[key] { frame = frame.union(area) }
        }
        if frame.isNull || frame.isEmpty { frame = drawing.bounds }
        return try SlideViewpoint(bounds: frame, size: size, framing: slide.style.camera, zoom: deck.settings.zoom)
    }

    /// Don't leave a few strokes of a neighboring title at the edge of a
    /// close-up. A deliberately cropped target always honors its own framing.
    package func partiallyVisibleLabels(at index: Int, camera: SlideViewpoint, size: CGSize) -> Set<IdeaID> {
        let slide = deck.slides[index]
        guard !slide.overview, deck.settings.visibility != .current else { return [] }
        let focused = Set(slide.targets)
        let area = CGRect(origin: .zero, size: size)
        let projection = camera.transform
        var omitted = Set<IdeaID>()
        for (key, box) in drawing.labelBounds where !focused.contains(key) {
            let rect = box.applying(projection)
            if rect.intersects(area) && !area.contains(rect) { omitted.insert(key) }
        }
        return omitted
    }

    public func orbit(at index: Int, size: CGSize) throws -> Orbit {
        guard deck.slides.indices.contains(index), let spatial else { throw PresentationError.invalidSlide }
        let slide = deck.slides[index]
        let framing = slide.style.camera
        let start = (file.map.space.saved ?? Orbit()).turned(yaw: Float(framing.rotation), elevation: 0)
        let lens = try spatial.layout.fitted(
            size: size, from: start, on: Set(slide.targets), padding: min(size.width, size.height) * 0.11)
        let zoomed = lens.orbit.zoomed(by: Float(deck.settings.zoom * framing.zoom))
        let shift = CGSize(width: size.width * framing.offset.width, height: size.height * framing.offset.height)
        return try Perspective(orbit: zoomed, size: size).panned(by: shift)
    }

    private enum Angle {
        case plane(SlideViewpoint)
        case space(Orbit)
        func toward(_ next: Angle, at value: Double, bounce: Bool) -> Angle? {
            switch (self, next) {
            case (.plane(let a), .plane(let b)): .plane(a.toward(b, fraction: value, bounce: bounce))
            case (.space(let a), .space(let b)): .space(a.toward(b, fraction: Float(value), bounce: bounce))
            default: nil
            }
        }
    }

    /// Lay out spatial labels in a fixed coordinate system. Changing movie
    /// resolution or the preview window only changes the sampling density.
    public func draw(_ frame: PresentationFrame, in cg: CGContext, size: CGSize, reducedMotion: Bool = false)
        throws
    {
        try Task.checkCancellation()
        let area = CGRect(origin: .zero, size: size)
        let index = frame.index
        guard deck.slides.indices.contains(index), size.width > 0, size.height > 0, size.isMapSize else {
            throw PresentationError.invalidSlide
        }
        let factor = min(size.width / 960, size.height / 540)
        let spaceSize = CGSize(width: size.width / factor, height: size.height / factor)
        func angle(_ i: Int) throws -> Angle {
            switch mode(at: i) {
            case .flat: .plane(try viewpoint(at: i, size: size))
            case .spatial: .space(try orbit(at: i, size: spaceSize))
            }
        }
        let next = try angle(index)
        let settings = deck.settings
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.clip(to: area)
        func canvas() {
            cg.setFillColor(drawing.paper)
            cg.fill(area)
            if let background {
                var style = MapBackdrop(key: "")
                style.opacity = 1
                BackdropLayer(image: background, style: style).draw(cg, area: area)
            }
        }
        func render(_ position: Int, _ camera: Angle, alpha: Double = 1, shift: CGFloat = 0) throws {
            guard alpha > 0 else { return }
            cg.saveGState()
            defer { cg.restoreGState() }
            cg.translateBy(x: shift, y: 0)
            cg.clip(to: area)
            if alpha < 1 { cg.setAlpha(alpha); cg.beginTransparencyLayer(auxiliaryInfo: nil) }
            defer { if alpha < 1 { cg.endTransparencyLayer() } }
            canvas()
            let keys = subset(for: position)
            switch camera {
            case .plane(let eye):
                let omitted = partiallyVisibleLabels(at: position, camera: eye, size: size)
                cg.concatenate(eye.transform)
                drawing.draw(in: cg, including: keys, showBackdrop: background == nil, omittingLabels: omitted)
            case .space(let view):
                guard let spatial else { throw PresentationError.unavailable }
                let lens = try Perspective(orbit: view, size: spaceSize)
                cg.scaleBy(x: factor, y: factor)
                let sample = max(
                    1 / CGFloat(540),
                    min(
                        factor * max(1, cg.ctm.a.magnitude / factor),
                        8192 / max(spaceSize.width, spaceSize.height),
                        sqrt(24_000_000 / (spaceSize.width * spaceSize.height))))
                try spatial.draw(
                    in: cg, lens: lens, sky: settings.sky, including: keys,
                    focus: Set(deck.slides[position].targets), scale: sample, transparent: background != nil)
            }
        }
        let transition = reducedMotion ? .cut : settings.transition
        if let previous = frame.previous, transition != .cut, frame.progress < 1 {
            let start = try angle(previous)
            let f = frame.progress, t = f * f * (3 - 2 * f)
            if transition == .slide {
                try render(previous, start, shift: -t * size.width)
                try render(index, next, shift: (1 - t) * size.width)
            } else if (transition == .glide || transition == .bounce),
                let middle = start.toward(next, at: f, bounce: transition == .bounce)
            {
                if subset(for: previous) == subset(for: index) {
                    try render(f < 0.5 ? previous : index, middle)
                } else {
                    try render(previous, middle)
                    try render(index, middle, alpha: t)
                }
            } else {
                try render(previous, start)
                try render(index, next, alpha: t)
            }
        } else {
            try render(index, next)
        }
        if let logo { drawLogo(logo, in: cg, size: size) }
    }
    private func drawLogo(_ logo: CGImage, in cg: CGContext, size: CGSize) {
        let pad = min(size.width, size.height) * 0.035
        let imageSize = CGSize(width: logo.width, height: logo.height)
        let rect = MapImage.fit(
            imageSize, in: CGRect(x: 0, y: 0, width: size.width * 0.17, height: size.height * 0.10))
        let left = deck.settings.corner == .bottomLeft || deck.settings.corner == .topLeft
        let top = deck.settings.corner == .topLeft || deck.settings.corner == .topRight
        let site = CGRect(
            x: left ? pad : size.width - pad - rect.width, y: top ? pad : size.height - pad - rect.height,
            width: rect.width, height: rect.height)
        Graphic.picture(logo, site, 0).draw(in: cg)
    }
}
