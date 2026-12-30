import CoreGraphics
import Foundation
import MindaCore
import MindaExamples
import MindaFiles
import MindaGeometry
import MindaRender
import Observation

@Observable final class IllustrationShelf {
    private var catalog: ExampleCatalog?
    var query = "" { didSet { refresh() } }
    var field: ExampleField? { didSet { refresh() } }
    private(set) var results: [ExampleTopic] = []
    private var selection: String?
    var current: ExampleTopic? {
        results.first { $0.id == selection } ?? results.first
    }
    var loaded: Bool { catalog != nil }

    func load() async throws {
        if catalog == nil { catalog = try await ExampleProof.catalog() }
        refresh()
    }
    private func refresh() {
        results = catalog?.results(in: field, query: query) ?? []
        if !results.contains(where: { $0.id == selection }) { selection = results.first?.id }
    }

    func clear() { field = nil; query = ""; selection = nil }
    func select(_ id: String) {
        if results.contains(where: { $0.id == id }) { selection = id }
    }
    func move(by delta: Int) {
        let i = results.firstIndex { $0.id == selection } ?? 0
        if results.indices.contains(i + delta) { selection = results[i + delta].id }
    }

    static func credits(in file: MapFile) -> String {
        guard !file.map.artworkCredits.isEmpty else { return "" }
        let keys = file.referencedKeys
        let notices = Set(file.map.artworkCredits.compactMap { keys.contains($0.key) ? $0.value.notice : nil })
        return notices.sorted().joined(separator: "\n\n")
    }
}

enum IllustrationPlacement: String, Identifiable {
    case attach = "Attach to Idea"
    case floating = "Floating Picture"
    case fill = "Idea Artwork"
    case topic = "New Central Idea"
    case replace = "Replace Picture"
    case background = "Map Background"
    case document = "New Map"

    var id: Self { self }
    static func options(for editor: EditorSession?) -> [Self] {
        guard let editor else { return [.document] }
        var options: [Self] = [.floating, .topic]
        if let picture = editor.selectedPicture {
            if picture.editor == nil && picture.workbook == nil { options.append(.replace) }
        } else if editor.selection.count == 1, let idea = editor.current {
            options.insert(.attach, at: 0)
            if idea.kind == .central || idea.kind == .box { options.append(.fill) }
        }
        return options + [.background, .document]
    }
    var action: String {
        switch self {
        case .document: "Create Map"
        case .background: "Set Background"
        case .fill: "Set Artwork"
        case .replace: "Replace"
        default: "Insert"
        }
    }
}

/// Read artwork on demand without constructing an example document or its secondary images.
nonisolated struct ShelfArtwork: Sendable {
    let bytes: Data
    let credit: ArtCredit
    let size: CGSize

    @concurrent static func load(_ topic: ExampleTopic) async throws -> Self {
        try Task.checkCancellation()
        let bytes = try topic.art.png()
        guard let image = MapImage.decode(bytes) else { throw MapError.invalidFile }
        return Self(
            bytes: bytes, credit: topic.illustrationCredit,
            size: CGSize(width: image.width, height: image.height))
    }

    private actor Thumbnails {
        private let cache = NSCache<NSString, CGImage>()
        init() { cache.totalCostLimit = 14 * 1024 * 1024 }
        func image(_ topic: ExampleTopic) throws -> CGImage {
            try Task.checkCancellation()
            if let image = cache.object(forKey: topic.id as NSString) { return image }
            guard
                let image = try autoreleasepool(invoking: {
                    MapImage.decode(try topic.art.png(), longestSide: 360)
                })
            else { throw MapError.invalidFile }
            try Task.checkCancellation()
            cache.setObject(image, forKey: topic.id as NSString, cost: image.bytesPerRow * image.height)
            return image
        }
    }

    private static let thumbnails = Thumbnails()
    static func thumbnail(_ topic: ExampleTopic) async throws -> CGImage {
        try await thumbnails.image(topic)
    }

    private func illustrate(_ id: IdeaID, in file: inout MapFile) throws {
        try file.map.modify(id) { idea in
            idea.size = CGSize(width: min(360, max(208, CGFloat(credit.title.count) * 12)), height: 86)
        }
        try file.insertPicture(bytes, size: size, placement: .attached(id), preferredWidth: 188, credit: credit)
    }

    func newMap() throws -> MapFile {
        var file = MapFile(map: MindMap(title: credit.title))
        let id = file.map.ideas[0].id
        try illustrate(id, in: &file)
        try file.validate()
        return file
    }

    func addTopic(to file: inout MapFile, near bounds: CGRect) throws -> IdeaID {
        let point = CGPoint(x: bounds.midX, y: bounds.maxY + 300)
        let id = try file.map.addRoot(title: credit.title, at: point)
        try illustrate(id, in: &file)
        return id
    }
}

extension LibrarySelection {
    func insert(_ art: ShelfArtwork, as placement: IllustrationPlacement, editor: EditorSession) throws {
        try check(editor)
        guard IllustrationPlacement.options(for: editor).contains(placement) else { throw LibraryError.wrongKind }
        if placement == .topic {
            let bounds = editor.scene?.bounds ?? .zero
            var newID: IdeaID?
            try editor.document.edit("Insert Illustrated Idea", undo: editor.undo) { file in
                newID = try art.addTopic(to: &file, near: bounds)
            }
            editor.synchronize()
            editor.showMap()
            editor.select(newID, reveal: true)
            editor.fit()
            return
        }
        let destination: PicturePlacement
        switch placement {
        case .attach, .fill:
            guard let id = ids.last else { throw LocalIssue.stale }
            destination = placement == .attach ? .attached(id) : .idea(id)
        case .floating: destination = .floating(editor.defaultImagePoint)
        case .replace:
            guard let picture else { throw LocalIssue.stale }
            destination = .replace(picture)
        case .background: destination = .background
        case .document, .topic: throw LibraryError.wrongKind
        }
        try editor.placeImage(art.bytes, as: destination, credit: art.credit)
    }
}
