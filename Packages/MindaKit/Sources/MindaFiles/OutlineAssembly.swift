import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// A file adapter only describes the content it recognizes. Identity
/// allocation, local link policy, layout and validation are shared.
struct OutlineTopic {
    var title: String
    var key: String?
    var note: String?
    var links = [String]()
    var documents = [MapLink]()
    var boundary: String?
    var icons = [String]()
    var folded = false
    var box = false
    var left: Bool?
    var foreground: String?
    var stroke: String?
    var fill: String?
    var family: String?
    var points: Double?
    var bold: Bool?
    var italic: Bool?
    var picture: OutlineImage?
    var additionalPictures = [OutlineImage]()
    var task: PlanItem?
    init(_ title: String, key: String? = nil) { self.title = title; self.key = key }
}

final class OutlineAssembly {
    var vintage: LegacyMap?
    var title: String
    var warnings = Set<ExchangeNotice>()
    private var entries = [(topic: OutlineTopic, parent: Int?, id: IdeaID)]()
    private var names = [String: IdeaID]()
    private var arrows = [(from: String, to: String, title: String)]()
    private var groups = [Boundary]()
    private var membership = 0
    private var documents = [String: Data]()
    private var paths = [String: String]()
    private var remaining = 64 * 1024 * 1024

    func consumeMedia(_ data: Data) throws {
        guard data.count <= remaining else { throw MapError.limitExceeded }
        remaining -= data.count
    }

    init(_ title: String) { self.title = title }
    var count: Int { entries.count }

    @discardableResult func add(_ topic: OutlineTopic, under parent: Int?) throws -> Int {
        try Task.checkCancellation()
        guard parent.map(entries.indices.contains) != false else { throw MapError.invalidGraph }
        remaining -= topic.title.utf8.count + (topic.note?.utf8.count ?? 0) + (topic.picture?.data.count ?? 0)
        for image in topic.additionalPictures { remaining -= image.data.count }
        guard count < 200_000, remaining >= 0, topic.title.utf8.count <= 1_000_000,
            topic.links.count + topic.documents.count <= 1024, topic.icons.count <= 128
        else { throw MapError.limitExceeded }
        let id = UUID().uuidString
        if let key = topic.key, !key.isEmpty {
            guard key.utf8.count <= 1024, names.updateValue(id, forKey: key) == nil else {
                throw MapError.invalidGraph
            }
        }
        if let name = topic.boundary { try enclose([id], title: name) }
        entries.append((topic, parent, id))
        return entries.count - 1
    }

    private func enclose(_ ids: [IdeaID], title: String) throws {
        guard groups.count < 100_000, title.utf8.count <= 1_000_000 else { throw MapError.limitExceeded }
        membership += ids.count
        guard membership <= 500_000 else { throw MapError.limitExceeded }
        groups.append(Boundary(members: ids, title: title))
    }

    func enclose(_ children: [Int], range: String?, title: String?) throws {
        guard let range, range.utf8.count <= 48, range.first == "(", range.last == ")" else {
            warnings.insert(.incomplete); return
        }
        let parts = range.dropFirst().dropLast().split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count == 2, let start = Int(parts[0].trimmingCharacters(in: .whitespaces)),
            let end = Int(parts[1].trimmingCharacters(in: .whitespaces)),
            children.indices.contains(start), children.indices.contains(end), start <= end
        else {
            warnings.insert(.incomplete); return
        }
        guard end - start + 1 <= 500_000 - membership else { throw MapError.limitExceeded }
        try enclose(children[start...end].map { entries[$0].id }, title: title ?? "")
    }

    func embed(path: String, data: Data, name: String) throws -> MapLink {
        let key: String
        if let existing = paths[path] {
            key = existing
        } else {
            try consumeMedia(data)
            key = "media/" + UUID().uuidString
            paths[path] = key
            documents[key] = data
        }
        return MapLink(name: name, kind: .attachment, resourceKey: key)
    }

    func connect(_ from: String?, _ to: String?, title: String = "") {
        guard let from, let to, !from.isEmpty, !to.isEmpty, from != to else {
            warnings.insert(.incomplete); return
        }
        arrows.append((from, to, title))
    }

    func link(_ value: String) -> MapLink? {
        let mail = value.lowercased().hasPrefix("mailto:")
        let address = mail ? String(value.dropFirst(7)) : value
        let item = MapLink(name: address, kind: mail ? .email : .web, address: address)
        guard item.externalURL != nil else { warnings.insert(.unsafeLink); return nil }
        return item
    }
    private func color(_ value: String?) -> String? {
        guard let value else { return nil }
        let item = value.hasPrefix("#") ? String(value.dropFirst()) : value
        guard item.utf8.count == 6,
            item.utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) })
        else {
            warnings.insert(.type); return nil
        }
        return "#" + item.uppercased()
    }
    func finish(_ format: OutlineFormat) throws -> OutlineImport {
        try Task.checkCancellation()
        guard !entries.isEmpty else { throw MapError.invalidFile }
        let forest = entries.lazy.filter { $0.parent == nil }.prefix(2).count > 1
        var map = MindMap(title: title.isEmpty ? "Imported Map" : title)
        var resources = documents
        let wrapper = forest ? map.ideas[0].id : nil
        if !forest { map.ideas = [] } else { warnings.insert(.roots) }
        let extra = map.ideas.count
        var collapsed = [Int]()
        var ordinal = [IdeaID: Int]()
        let directed = entries.contains { $0.topic.left != nil && $0.parent == 0 }
        map.arrangement.balanced = !directed
        for (topic, parent, id) in entries {
            try Task.checkCancellation()
            let key = parent.map { entries[$0].id } ?? wrapper
            let kind: IdeaKind = key == nil ? .central : (topic.box ? .box : .branch)
            var idea = Idea(id: id, parent: key, kind: kind, title: topic.title)
            if let key {
                let n = ordinal[key, default: 0]
                ordinal[key] = n + 1
                idea.order = n
                let owner = map.ideas[parent.map { $0 + extra } ?? 0]
                if owner.parent == nil {
                    idea.style.ink = map.theme.palette[n % map.theme.palette.count]
                    idea.position.x = topic.left == true ? -160 : 160
                    idea.style.bold = true
                    idea.style.fontSize = 20
                } else {
                    idea.style.ink = owner.style.ink
                }
            }
            if let value = color(topic.foreground) { idea.style.text = value }
            if let value = color(topic.fill) { idea.style.fill = value }
            if let value = color(topic.stroke) { idea.style.ink = value }
            if let family = topic.family, family.utf8.count <= 1024 { idea.style.fontFamily = family }
            if let size = topic.points, (5...240).contains(size) { idea.style.fontSize = size }
            if let value = topic.bold { idea.style.bold = value }
            if let value = topic.italic { idea.style.italic = value }
            if kind != .branch {
                let estimate = CGFloat(topic.title.count) * idea.style.fontSize * 0.65 + 40
                idea.size.width = max(idea.size.width, min(430, estimate))
                let lines = min(16, max(1, ceil(estimate / idea.size.width)))
                idea.size.height = max(idea.size.height, lines * idea.style.fontSize * 1.35 + 26)
            }
            if let note = topic.note, !note.isEmpty { idea.content.note = MapNote(note) }
            idea.content.links = topic.links.compactMap(link) + topic.documents
            idea.task = topic.task
            var gap: CGFloat = 0
            for art in [topic.picture].compactMap({ $0 }) + topic.additionalPictures {
                let key = "media/" + UUID().uuidString
                resources[key] = art.data
                let scale = min(1, 160 / max(art.size.width, art.size.height))
                let size = CGSize(width: art.size.width * scale, height: art.size.height * scale)
                var image = Picture(owner: idea.id, key: key, frame: CGRect(origin: .zero, size: size))
                if kind == .branch {
                    image.relative = true
                    image.frame.origin = CGPoint(x: 0.58, y: size.height / 2 + 28 + idea.style.fontSize + gap)
                } else {
                    image.frame.origin = CGPoint(x: (idea.size.width - size.width) / 2, y: -size.height - 16 - gap)
                }
                gap += size.height + 12
                map.pictures.append(image)
            }
            idea.icons = topic.icons
            if topic.folded { collapsed.append(map.ideas.count) }
            map.ideas.append(idea)
        }
        for arrow in arrows {
            guard let a = names[arrow.from], let b = names[arrow.to] else {
                warnings.insert(.incomplete); continue
            }
            var item = Connection(from: a, to: b)
            item.title = arrow.title
            map.connections.append(item)
        }
        map.boundaries = groups
        if let vintage, try vintage.place(on: &map, ids: names, warnings: &warnings) {
            warnings.remove(.arranged)
        } else {
            try map.arrange()
        }
        for index in collapsed { map.ideas[index].collapsed = true }
        var file = MapFile(map: map, resources: resources)
        try vintage?.attach(to: &file, ids: names, builder: self)
        try file.validate()
        try Task.checkCancellation()
        return OutlineImport(file: file, format: format, notices: warnings.sorted { $0.rawValue < $1.rawValue })
    }
}
