import CryptoKit
import Foundation
import MindaCore

/// A companion to the ordinary drawing. Never substitute a second graph for the XML.
/// Hashes detect stale data after an edit by another reader, not authorship.
struct IMXEdits: Codable {
    private static let path = "petaminda/edits.json"
    private static let limit = 32 * 1024 * 1024
    private static let fields: Set<String> = ["example", "collection", "credit", "license", "language"]

    private struct Detail: Codable {
        var diagram: IdeaDiagram?
        var spatial: SpatialIdea?
        var offset: CGPoint?
        var pinned: Bool
        var icons: [String]?
        var iconSize: CGFloat?
        var content: IdeaContent?
        var credit: ArtCredit?
    }

    private struct Artwork: Codable {
        var caption: String
        var alternate: String?
        var source: String?
        var editor: DrawingKind?
        var credit: ArtCredit?
        var follows: Bool?
    }

    private var version = 1
    private var hashes = [String: Data]()
    private var details = [IdeaID: Detail]()
    private var artwork = [String: Artwork]()
    private var links = [String: LinkAppearance]()
    private var diagrams: DiagramOptions?
    private var space: SpatialSettings?
    private var arrangement: MapArrangement?
    private var schedule: ScheduleOptions?
    private var badges: String?
    private var filters: [SavedFilter]?
    private var boundaries: [Boundary]?
    private var presentations: PresentationLibrary?
    private var defaults: DeckSettings?
    private var background: MapBackdrop?
    private var tags: [MapTag]?
    private var metadata = [String: String]()

    private static func safe(_ content: IdeaContent) -> IdeaContent {
        var value = content
        value.links = content.links.compactMap { item in
            var link = item
            switch link.kind {
            case .web, .email: guard link.externalURL != nil else { return nil }
            case .audio, .attachment: link.address = ""
            case .file, .child, .unresolved: return nil
            }
            link.localID = nil
            if link.autoplay == true { link.autoplay = false }
            return link
        }
        if var note = value.note {
            for index in note.spans.indices {
                guard let address = note.spans[index].link else { continue }
                if MapLink(name: "URL", kind: .web, address: address).externalURL == nil {
                    note.spans[index].link = nil
                }
            }
            value.note = note
        }
        return value
    }

    private var resources: Set<String> {
        var keys = presentations?.resourceKeys ?? []
        keys.formUnion([background?.key, diagrams?.boardBackground?.key, diagrams?.webBackground?.key].compactMap { $0 })
        keys.formUnion(artwork.values.compactMap(\.source))
        for detail in details.values {
            keys.formUnion(detail.icons?.compactMap(Idea.customIconKey) ?? [])
            keys.formUnion(detail.content?.links.compactMap(\.resourceKey) ?? [])
        }
        return keys
    }

    private static func valid(_ key: String) -> Bool {
        ResourceName.valid(key) && (key.hasPrefix("media/") || key.hasPrefix("data/"))
    }

    private static func digests(_ files: [String: Data]) -> [String: Data] {
        files.mapValues { Data(SHA256.hash(data: $0)) }
    }

    static func append(_ file: MapFile, to files: inout [String: Data], notices: inout Set<ExchangeNotice>) throws {
        let map = file.map
        var extra = Self()
        if map.diagrams != DiagramOptions() { extra.diagrams = map.diagrams }
        if map.space != SpatialSettings() { extra.space = map.space }
        if map.arrangement != MapArrangement() {
            extra.arrangement = map.arrangement
            notices.insert(.layouts)
        }
        var ordinary = ScheduleOptions()
        ordinary.automatic = map.scheduleOptions.automatic
        if map.scheduleOptions != ordinary {
            extra.schedule = map.scheduleOptions
            notices.insert(.task)
        }
        if map.taskBadges != .all { extra.badges = map.taskBadges.rawValue }
        if !map.savedFilters.isEmpty { extra.filters = map.savedFilters }
        if !map.boundaries.isEmpty { extra.boundaries = map.boundaries }
        if !map.presentations.decks.isEmpty { extra.presentations = map.presentations }
        extra.defaults = map.presentationDefaults
        extra.background = map.backdrop
        if !map.tags.isEmpty { extra.tags = map.tags }
        extra.metadata = map.metadata.filter { fields.contains($0.key) }
        for link in map.connections { extra.links[link.id] = link.appearance }
        for node in map.ideas {
            let icons = node.icons.contains { Idea.customIconKey($0) != nil || $0.hasPrefix("emoji:") }
            let credit = node.imageKey.flatMap { map.artworkCredits[$0] }
            let content = safe(node.content)
            if content != node.content { notices.insert(.content) }
            guard node.diagram != IdeaDiagram() || node.spatial != SpatialIdea() || node.labelOffset != nil
                || node.pinned || icons || node.iconSize != nil || content.hasDetails || credit != nil
            else { continue }
            extra.details[node.id] = Detail(
                diagram: node.diagram == IdeaDiagram() ? nil : node.diagram,
                spatial: node.spatial == SpatialIdea() ? nil : node.spatial,
                offset: node.labelOffset, pinned: node.pinned, icons: icons ? node.icons : nil,
                iconSize: node.iconSize, content: content.hasDetails ? content : nil, credit: credit)
        }
        for picture in map.pictures {
            let credit = map.artworkCredits[picture.key]
            guard !picture.caption.isEmpty || picture.alternateText != nil || picture.sourceKey != nil
                || picture.followsBranch != nil || credit != nil else { continue }
            let editor = picture.sourceKey == nil ? nil : picture.sourceType
            extra.artwork[picture.id] = Artwork(
                caption: picture.caption, alternate: picture.alternateText,
                source: editor == nil ? nil : picture.sourceKey, editor: editor,
                credit: credit, follows: picture.followsBranch)
        }
        guard !extra.details.isEmpty || !extra.artwork.isEmpty || !extra.links.isEmpty
            || extra.diagrams != nil || extra.space != nil || extra.arrangement != nil
            || extra.schedule != nil || extra.badges != nil || extra.filters != nil
            || extra.boundaries != nil || extra.presentations != nil || extra.defaults != nil
            || extra.background != nil || extra.tags != nil || !extra.metadata.isEmpty
        else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        for key in extra.resources {
            guard valid(key), let bytes = file.resources[key], files[key] == nil || files[key] == bytes
            else { throw MapError.invalidFile }
            files[key] = bytes
        }
        extra.hashes = digests(files)
        let data = try encoder.encode(extra)
        guard data.count <= limit else { throw MapError.limitExceeded }
        files[path] = data
        notices.insert(.editingData)
    }

    static func restore(in file: inout MapFile) throws {
        guard let data = file.resources[path] else { return }
        guard data.count <= limit else { throw MapError.limitExceeded }
        var original = file.resources
        original[path] = nil
        guard let extra = try? JSONDecoder().decode(Self.self, from: data),
            extra.version == 1, extra.hashes == digests(original),
            extra.metadata.keys.allSatisfy(fields.contains),
            extra.resources.allSatisfy({ valid($0) && original[$0] != nil })
        else { throw MapError.invalidFile }
        try extra.apply(to: &file)
    }

    private func apply(to file: inout MapFile) throws {
        var map = file.map
        if let diagrams { map.diagrams = diagrams }
        if let space { map.space = space }
        if let arrangement { map.arrangement = arrangement }
        if let schedule { map.scheduleOptions = schedule }
        if let badges {
            guard let value = TaskBadgeMode(rawValue: badges) else { throw MapError.invalidFile }
            map.taskBadges = value
        }
        if let filters { map.savedFilters = filters }
        if let boundaries { map.boundaries = boundaries }
        if let presentations { map.presentations = presentations }
        if let defaults { map.presentationDefaults = defaults }
        if let background { map.backdrop = background }
        if let tags { map.tags = tags }
        map.metadata.merge(metadata) { _, value in value }
        guard Set(details.keys).isSubset(of: map.ideas.map(\.id)),
            Set(artwork.keys).isSubset(of: map.pictures.map(\.id)),
            Set(links.keys).isSubset(of: map.connections.map(\.id))
        else { throw MapError.invalidFile }
        for i in map.ideas.indices {
            var idea = map.ideas[i]
            guard let detail = details[idea.id] else { continue }
            if let diagram = detail.diagram { idea.diagram = diagram }
            if let spatial = detail.spatial { idea.spatial = spatial }
            if let icons = detail.icons { idea.icons = icons }
            if let content = detail.content {
                guard Self.safe(content) == content else { throw MapError.invalidFile }
                idea.content = content
            }
            idea.pinned = detail.pinned
            idea.labelOffset = detail.offset
            idea.iconSize = detail.iconSize
            if let credit = detail.credit, let key = idea.imageKey { map.artworkCredits[key] = credit }
            map.ideas[i] = idea
        }
        for i in map.pictures.indices {
            var picture = map.pictures[i]
            guard let detail = artwork[picture.id] else { continue }
            picture.caption = detail.caption
            picture.alternateText = detail.alternate
            picture.followsBranch = detail.follows
            if let credit = detail.credit { map.artworkCredits[picture.key] = credit }
            guard (detail.editor == nil) == (detail.source == nil) else { throw MapError.invalidFile }
            if let editor = detail.editor {
                picture.editor = editor.rawValue
                picture.sourceKey = detail.source
                let data = try file.source(for: picture)
                switch editor {
                case .sketch: _ = try Sketch.read(data)
                case .table: _ = try TableBook.read(data)
                }
            }
            map.pictures[i] = picture
        }
        for i in map.connections.indices {
            if let value = links[map.connections[i].id] { map.connections[i].appearance = value }
        }
        file.map = map
    }
}
