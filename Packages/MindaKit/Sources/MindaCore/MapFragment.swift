import CoreGraphics
import Foundation

/// A subset of a document for the pasteboard and reusable snippets. The input map is never serialized wholesale.
public struct MapFragment: Equatable, Sendable {
    private struct Packet: Codable {
        var version: Int
        var map: MindMap
        var resources: [String: Data]
    }

    public let map: MindMap
    public let resources: [String: Data]
    public static let byteLimit = 64 * 1024 * 1024
    public static let itemLimit = 20_000

    private init(clean map: MindMap, resources: [String: Data]) throws {
        let file = MapFile(map: map, resources: resources)
        guard map.ideas.count <= Self.itemLimit, resources.count <= 4096,
            resources.values.reduce(0, { $0 + $1.count }) <= Self.byteLimit
        else { throw MapError.limitExceeded }
        try file.validate()
        guard map.metadata.isEmpty, map.containerIDs.isEmpty, map.presentations.decks.isEmpty,
            map.presentationDefaults == nil,
            Set(resources.keys) == file.referencedKeys,
            resources.keys.allSatisfy({ ResourceName.valid($0) })
        else { throw MapError.invalidFile }
        self.map = map
        self.resources = resources
    }

    public init(_ source: MapFile, ids: Set<IdeaID>, subtrees: Bool = true) throws {
        let index = try source.map.index()
        guard !ids.isEmpty, ids.allSatisfy({ index.positions[$0] != nil }) else { throw MapError.missingIdea }
        let keep = subtrees ? index.descendants(of: ids) : ids
        var portion = MindMap()
        portion.ideas = []
        var rank = 0
        for id in index.traversal where keep.contains(id) {
            guard let slot = index.positions[id] else { continue }
            var idea = source.map.ideas[slot]
            if idea.parent.map(keep.contains) != true {
                idea.parent = nil
                idea.incomingID = nil
                idea.sourcePoint = nil
                idea.targetPoint = nil
                idea.guides = []
                rank += 1
                idea.order = rank
            }
            idea.task?.predecessors.removeAll { !keep.contains($0.source) }
            portion.ideas.append(idea)
        }
        let referencedTags = Set(portion.ideas.flatMap { $0.content.tagIDs })
        portion.tags = source.map.tags.filter { referencedTags.contains($0.id) }
        portion.boundaries = source.map.boundaries.filter { $0.members.allSatisfy(keep.contains) }
        portion.pictures = source.map.pictures.filter { $0.owner.map(keep.contains) == true }
        portion.connections = source.map.connections.filter { keep.contains($0.from) && keep.contains($0.to) }
        let keys = MapFile(map: portion).referencedKeys
        portion.artworkCredits = source.map.artworkCredits.filter { keys.contains($0.key) }
        try self.init(clean: portion, resources: source.resources.filter { keys.contains($0.key) })
    }

    public init(outline: String) throws {
        guard outline.utf8.count <= 2_000_000 else { throw MapError.limitExceeded }
        var map = MindMap()
        map.ideas = []
        var stack = [(indent: Int, id: String)]()
        let lines = outline.split(whereSeparator: \.isNewline)
        guard lines.count <= Self.itemLimit else { throw MapError.limitExceeded }
        for raw in lines {
            let title = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if title.isEmpty { continue }
            let indent = raw.prefix(while: \.isWhitespace).reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            while let prior = stack.last, prior.indent >= indent { stack.removeLast() }
            let point = CGPoint(x: CGFloat(stack.count) * 210, y: CGFloat(map.ideas.count) * 64)
            var idea = Idea(parent: stack.last?.id, kind: .branch, title: title, position: point)
            idea.order = map.ideas.count
            map.ideas.append(idea)
            stack.append((indent, idea.id))
        }
        guard !map.ideas.isEmpty else { throw MapError.invalidFile }
        try self.init(clean: map, resources: [:])
    }

    public var outline: String {
        guard let index = try? map.index() else { return "" }
        return index.traversal.compactMap { id -> String? in
            guard let i = index.positions[id] else { return nil }
            let indent = String(repeating: "\t", count: min(128, index.depth[id] ?? 0))
            return indent + map.ideas[i].title.split(whereSeparator: \.isNewline).joined(separator: " ")
        }.joined(separator: "\n")
    }

    public func encoded() throws -> Data {
        let data = try JSONEncoder().encode(Packet(version: 1, map: map, resources: resources))
        guard data.count <= Self.byteLimit else { throw MapError.limitExceeded }
        return data
    }

    public static func decode(_ data: Data) throws -> MapFragment {
        guard data.count <= byteLimit else { throw MapError.limitExceeded }
        guard let decoded = try? JSONDecoder().decode(Packet.self, from: data), decoded.version == 1
        else { throw MapError.invalidFile }
        return try MapFragment(clean: decoded.map, resources: decoded.resources)
    }
}

extension MapFile {
    @discardableResult
    public mutating func paste(_ fragment: MapFragment, into parent: IdeaID?, at location: CGPoint? = nil) throws
        -> [IdeaID]
    {
        var newRoots: [IdeaID] = []
        let updated = try edited { target in
            newRoots = try target.append(fragment, to: parent, at: location)
        }
        self = updated
        return newRoots
    }

    private mutating func append(_ fragment: MapFragment, to parent: IdeaID?, at location: CGPoint?) throws
        -> [IdeaID]
    {
        let tree = try map.index()
        let source = try fragment.map.index()
        let peers: [IdeaID]
        let destination: CGPoint
        let reference = fragment.map.ideas[0].position
        if let parent {
            guard let slot = tree.positions[parent] else { throw MapError.missingIdea }
            let base = map.ideas[slot]
            if base.kind == .flow { throw MapError.invalidGraph }
            map.ideas[slot].collapsed = false
            peers = tree.children[parent] ?? []
            let direction: CGFloat =
                base.parent.flatMap({ tree.positions[$0] }).map {
                    map.ideas[$0].position.x > base.position.x ? -1 : 1
                } ?? 1
            let bottom = peers.compactMap { tree.positions[$0] }.map { map.ideas[$0].position.y }.max()
            destination =
                location
                ?? CGPoint(
                    x: base.position.x + direction * (245 + base.size.width / 2),
                    y: bottom.map { $0 + 94 } ?? base.position.y)
        } else {
            peers = tree.roots
            destination = location ?? reference.offset(by: CGSize(width: 48, height: 90))
        }
        let delta = CGSize(width: destination.x - reference.x, height: destination.y - reference.y)
        guard destination.isMapPoint else { throw MapError.invalidGraph }
        let ids = Dictionary(uniqueKeysWithValues: fragment.map.ideas.map { ($0.id, UUID().uuidString) })
        var assets = [String: String]()
        for (old, data) in fragment.resources {
            let prefix = old.hasPrefix("media/") ? "media/" : "data/"
            let credit = fragment.map.artworkCredits[old]
            let conflict = resources[old].map { $0 != data || map.artworkCredits[old] != credit } ?? false
            let key = conflict ? prefix + UUID().uuidString : old
            if let credit { map.artworkCredits[key] = credit }
            assets[old] = key
            resources[key] = data
        }
        let tags = map.mergeTags(fragment.map.tags)
        var roots: [IdeaID] = []
        map.number(peers, using: tree.positions)
        for original in source.traversal {
            guard let index = source.positions[original], let id = ids[original] else {
                throw MapError.invalidGraph
            }
            var item = fragment.map.ideas[index]
            item.id = id
            if var task = item.task {
                for index in task.predecessors.indices {
                    guard let replacement = ids[task.predecessors[index].source] else {
                        throw ScheduleError.invalidDependency
                    }
                    task.predecessors[index].source = replacement
                }
                item.task = task
            }
            item.position = item.position.offset(by: delta)
            item.sourcePoint = item.sourcePoint?.offset(by: delta)
            item.targetPoint = item.targetPoint?.offset(by: delta)
            if item.attributes["relativeControls"] != "true" {
                item.guides = item.guides.map { $0.offset(by: delta) }
            }
            if var details = item.supplements {
                details.tagIDs = details.tagIDs.compactMap { tags[$0] }
                for i in details.links.indices {
                    details.links[i].resourceKey = details.links[i].resourceKey.flatMap { assets[$0] }
                }
                item.content = details
            }
            for i in item.icons.indices {
                if let key = Idea.customIconKey(item.icons[i]), let asset = assets[key] {
                    item.icons[i] = "local:" + asset
                }
            }
            item.imageKey = item.imageKey.flatMap { assets[$0] }
            if let owner = item.parent {
                item.parent = ids[owner]
            } else {
                item.parent = item.kind == .flow ? nil : parent
                roots.append(id)
                item.order = peers.count + roots.count
                item.isHidden = false
                if item.parent == nil, item.kind == .branch || item.kind == .box {
                    item.kind = .central
                    if item.size == .zero { item.size = CGSize(width: 200, height: 80) }
                } else if item.parent != nil, item.kind == .central || item.kind == .floating {
                    item.kind = .box
                }
            }
            item.incomingID = item.parent == nil ? nil : UUID().uuidString
            map.ideas.append(item)
        }
        for var image in fragment.map.pictures {
            image.id = UUID().uuidString
            image.owner = image.owner.flatMap { ids[$0] }
            image.key = assets[image.key] ?? image.key
            image.workbook = image.workbook.flatMap { assets[$0] }
            image.sourceKey = image.sourceKey.flatMap { assets[$0] }
            map.pictures.append(image)
        }
        let copied = fragment.map.boundaries.map { original in
            var group = original
            group.id = UUID().uuidString
            group.members = original.members.compactMap { ids[$0] }
            return group
        }
        if !copied.isEmpty { map.boundaries += copied }
        for var link in fragment.map.connections {
            guard let a = ids[link.from], let b = ids[link.to] else { throw MapError.invalidGraph }
            link.id = UUID().uuidString
            link.from = a
            link.to = b
            if !link.relative { link.points = link.points.map { $0.offset(by: delta) } }
            map.connections.append(link)
        }
        return roots
    }
}
