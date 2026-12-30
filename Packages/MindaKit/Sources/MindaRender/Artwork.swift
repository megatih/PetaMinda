import CoreGraphics
import Foundation
import ImageIO
import MindaCore
import MindaGeometry
import UniformTypeIdentifiers

public enum ArtworkSource: Sendable, Equatable {
    case map, diagram(DiagramKind), time, project, table, space(Orbit?), slide(UUID, Int)
    public var supportsPaths: Bool {
        switch self {
        case .map, .diagram: true;
        default: false
        }
    }
    public var supportsAlpha: Bool {
        switch self {
        case .map, .diagram, .space: true;
        default: false
        }
    }
}

public struct ArtworkSize: Equatable, Sendable {
    public enum Axis: Sendable, CaseIterable { case longest, width, height, natural }
    public var axis = Axis.longest
    public var pixels = 1920
    public var transparent = false
    public var quality = 0.9
    public init() {}
}

/// An immutable drawing shared by the destination chooser, file encoders
/// and paper layout. All transforms map document points to a flipped page.
public struct Artwork {
    enum Content {
        case map(MapScene)
        case diagram(DiagramScene)
        case schedule(ScheduleScene, table: CGFloat, chart: Bool)
        case space(SpaceScene, Perspective)
        case slide(SlideScene, Int)
    }
    let content: Content
    let labels: [IdeaID: String]
    public let title: String
    public let area: CGRect
    public let source: ArtworkSource

    public init(_ original: MapFile, source: ArtworkSource = .map, root: IdeaID? = nil) throws {
        try Task.checkCancellation()
        try original.validate()
        var file = original
        if let root {
            guard let branch = original.map.idea(root) else { throw MapError.missingIdea }
            if case .slide = source { throw MapError.invalidFile }
            file = try original.filter([root], mode: .showChildren)
            let tree = try original.map.index()
            for i in file.map.ideas.indices {
                let id = file.map.ideas[i].id
                guard let index = tree.positions[id], id != root else { continue }
                file.map.ideas[i].isHidden = original.map.ideas[index].isHidden
                file.map.ideas[i].collapsed = original.map.ideas[index].collapsed
            }
            title = branch.title.isEmpty ? "Untitled" : branch.title
        } else {
            title = file.map.title
        }
        self.source = source
        labels = Dictionary(uniqueKeysWithValues: file.map.ideas.map { ($0.id, $0.title) })
        switch source {
        case .map:
            let scene = try MapScene(file)
            content = .map(scene)
            area = scene.bounds.insetBy(dx: -24, dy: -24)
        case .diagram(let kind):
            let scene = try DiagramScene(file, kind: kind)
            content = .diagram(scene)
            area = scene.bounds.insetBy(dx: -24, dy: -24)
        case .time, .project, .table:
            let scene = try ScheduleScene(file.map, mode: source == .time ? .time : .gantt, width: 1320)
            let table =
                source == .table ? ScheduleScene.tableWidth : (source == .project ? ScheduleScene.compactWidth : 0)
            content = .schedule(scene, table: table, chart: source != .table)
            area = CGRect(
                x: 0, y: 0, width: table + (source == .table ? 0 : scene.layout.bounds.width),
                height: ScheduleScene.headerHeight + scene.layout.bounds.height)
        case .slide(let id, let index):
            guard let deck = file.map.deck(id) else { throw PresentationError.unknownDeck }
            guard deck.slides.indices.contains(index) else { throw PresentationError.invalidSlide }
            content = .slide(try SlideScene(file, deck: deck), index)
            area = CGRect(x: 0, y: 0, width: 960, height: 540)
        case .space(let orbit):
            let scene = try SpaceScene(file)
            let size = CGSize(width: 1280, height: 720)
            let lens: Perspective
            if let viewpoint = orbit ?? file.map.space.saved, root == nil {
                lens = try Perspective(orbit: viewpoint, size: size)
            } else {
                lens = try scene.layout.fitted(size: size)
            }
            content = .space(scene, lens)
            area = CGRect(origin: .zero, size: size)
        }
        guard !area.isEmpty, area.width.isFinite, area.height.isFinite else { throw MapError.invalidGraph }
    }

    public func dimensions(_ options: ArtworkSize) throws -> CGSize {
        let pixels = CGFloat(options.pixels)
        let scale: CGFloat
        switch options.axis {
        case .natural: scale = 1
        case .width: scale = pixels / area.width
        case .height: scale = pixels / area.height
        case .longest: scale = pixels / max(area.width, area.height)
        }
        func measure(_ v: CGFloat) -> CGFloat {
            options.axis == .natural ? ceil(v) : max(1, (v * scale).rounded())
        }
        let width = measure(area.width), height = measure(area.height)
        guard scale > 0, (1...16384).contains(width), (1...16384).contains(height) else {
            throw MapError.limitExceeded
        }
        return CGSize(width: width, height: height)
    }

    func transform(_ size: CGSize) -> Camera {
        Camera.fitted(to: area, size: size, padding: 0, maximumScale: .greatestFiniteMagnitude)
    }

    public func draw(in cg: CGContext, camera: Camera, size: CGSize, transparent: Bool = false) throws {
        try Task.checkCancellation()
        let page = CGRect(origin: .zero, size: size)
        guard camera.scale > 0, camera.scale.isFinite, !page.isEmpty else { throw MapError.invalidFile }
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.clip(to: page)
        let clear = transparent && source.supportsAlpha
        if !clear {
            cg.setFillColor(.mapColor("#FFFFFF"))
            cg.fill(page)
        }
        switch content {
        case .map(let scene):
            if !clear { cg.setFillColor(scene.paper); cg.fill(page) }
            scene.draw(in: cg, camera: camera, showBackdrop: !clear)
        case .diagram(let scene):
            scene.draw(in: cg, camera: camera, viewport: page, transparent: clear)
        case .schedule(let scene, let table, let chart):
            cg.translateBy(x: camera.offset.x, y: camera.offset.y)
            cg.scaleBy(x: camera.scale, y: camera.scale)
            try scene.drawSection(cg, table: table, chart: chart, offset: 0, height: scene.layout.bounds.height)
        case .space(let scene, let lens):
            cg.translateBy(x: camera.offset.x, y: camera.offset.y)
            cg.scaleBy(x: camera.scale, y: camera.scale)
            try scene.draw(in: cg, lens: lens, scale: min(4, max(1, camera.scale)), transparent: clear)
        case .slide(let scene, let index):
            cg.translateBy(x: camera.offset.x, y: camera.offset.y)
            cg.scaleBy(x: camera.scale, y: camera.scale)
            try scene.draw(PresentationFrame(index: index), in: cg, size: area.size)
        }
        try Task.checkCancellation()
    }
}
