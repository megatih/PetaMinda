import Foundation
import MindaCore
import MindaFiles
import MindaRender

nonisolated struct DrawingChoices: Equatable, Sendable {
    var workspace = Workspace.map
    var deck: UUID?
    var slide = 0
    var table = false
    var orbit: Orbit?
    var root: IdeaID?
    var size = ArtworkSize()
    var embed = true

    @MainActor mutating func selectActive(_ editor: EditorSession) {
        workspace = editor.spaces.active
        if workspace == .spatial, !editor.space.fitting { orbit = editor.space.orbit }
        if workspace == .presentation {
            if let current = editor.presentation.deck,
                let saved = editor.document.file.map.deck(current.id),
                saved.slides.indices.contains(editor.presentation.index)
            {
                deck = saved.id; slide = editor.presentation.index
            }
            if deck == nil { workspace = .map }
        }
    }

    var supportsAlpha: Bool { workspace == .map || workspace == .spatial || workspace.diagram != nil }
    func drawing(_ file: MapFile) throws -> Artwork {
        let source: ArtworkSource
        switch workspace {
        case .time: source = .time
        case .project: source = table ? .table : .project
        case .presentation:
            guard let deck else { throw PresentationError.unknownDeck }
            source = .slide(deck, slide)
        case .spatial: source = .space(orbit)
        default: source = workspace.diagram.map(ArtworkSource.diagram) ?? .map
        }
        return try Artwork(file, source: source, root: workspace == .presentation ? nil : root)
    }
}

struct DrawingCatalog {
    struct Entry: Identifiable {
        let id: IdeaID
        let title: String
    }
    let decks: [SlideDeck]
    let roots: [Entry]
    init(_ editor: EditorSession, including extra: IdeaID? = nil) {
        let map = editor.document.file.map
        decks = map.presentations.decks.filter { !$0.slides.isEmpty }
        guard let index = try? map.index() else { roots = []; return }
        var list = [Entry]()
        var seen = Set<IdeaID>()
        let main = index.roots.first
        let branches = main.flatMap { index.children[$0] } ?? []
        for id in [editor.primary, extra].compactMap({ $0 }) + index.roots + branches {
            guard seen.insert(id).inserted, let slot = index.positions[id] else { continue }
            let label = map.ideas[slot].title.split(whereSeparator: \.isNewline).joined(separator: " ")
            let value = label.isEmpty ? "Untitled" : String(label.prefix(78))
            let prefix =
                id == main
                ? "Central idea"
                : id == editor.primary ? "Selection" : map.ideas[slot].parent == nil ? "Floating" : "Branch"
            list.append(Entry(id: id, title: prefix + " · " + value))
            if list.count == 250 { break }
        }
        roots = list
    }
}
