import CoreGraphics
import Foundation
import MindaCore
import MindaExamples
import MindaRender

struct ExampleSelection {
    enum Scope: Hashable {
        case all, featured, slides, schedule, worksheets
        case field(ExampleField)
    }
    var scope: Scope = .all
    var query = ""
    var id: String?

    func results(_ catalog: ExampleCatalog) -> [ExampleTopic] {
        switch scope {
        case .all: catalog.results(query: query)
        case .field(let field): catalog.results(in: field, query: query)
        case .featured: catalog.results(query: query).filter(\.featured)
        case .slides: catalog.results(query: query).filter { $0.slideCount > 0 }
        case .schedule: catalog.results(query: query).filter { $0.taskCount > 0 }
        case .worksheets: catalog.results(query: query).filter(\.hasWorksheet)
        }
    }

    func current(_ topics: [ExampleTopic]) -> ExampleTopic? {
        topics.first { $0.id == id } ?? topics.first
    }

    mutating func reset() { self = Self() }
}

/// Keep the small list images only. A canceled request must not resurrect
/// a row or delay work on the large proof for the current selection.
actor ExampleThumbnails {
    private let cache = NSCache<NSString, CGImage>()
    init() {
        cache.countLimit = 60
        cache.totalCostLimit = 10 * 1024 * 1024
    }

    func thumbnail(for topic: ExampleTopic) throws -> CGImage {
        try Task.checkCancellation()
        let key = topic.id as NSString
        if let ready = cache.object(forKey: key) { return ready }
        let image = try autoreleasepool {
            let scene = try MapScene(topic.makeMap())
            try Task.checkCancellation()
            return try scene.image(size: CGSize(width: 256, height: 166), padding: 9)
        }
        try Task.checkCancellation()
        cache.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        return image
    }
}

/// A proof is always expendable. An editable copy is built independently
/// with its own graph, pictures, deck and document identity.
nonisolated struct ExampleProof: Sendable {
    let illustration: CGImage
    let map: CGImage
    let paper: CGColor
    var paperSize: CGSize { CGSize(width: CGFloat(map.width) / 2, height: CGFloat(map.height) / 2) }

    init(file: MapFile) throws {
        guard let root = file.map.ideas.first?.id,
            let picture = file.map.pictures.first(where: { $0.owner == root }),
            let bytes = file.resources[picture.key], let art = MapImage.decode(bytes)
        else { throw MapError.invalidFile }
        let scene = try MapScene(file)
        try Task.checkCancellation()
        let size = scene.bounds.size
        illustration = art
        paper = scene.paper
        map = try scene.image(
            size: CGSize(width: 2 * ceil(size.width + 56), height: 2 * ceil(size.height + 56)), padding: 56)
    }

    @concurrent static func catalog() async throws -> ExampleCatalog { try ExampleCatalog.bundled() }

    @concurrent static func render(_ topic: ExampleTopic) async throws -> Self {
        try autoreleasepool { try Self(file: topic.makeMap()) }
    }

    @concurrent static func copy(_ topic: ExampleTopic) async throws -> MapFile {
        try autoreleasepool { try topic.makeMap() }
    }
}
