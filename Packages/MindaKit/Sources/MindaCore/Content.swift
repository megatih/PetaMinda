import Foundation

public struct NoteSpan: Codable, Equatable, Sendable {
    public var label: LabelRun
    public var background: String?
    public var strike = false
    public var link: String?
    public var alignment = "left"
    public init(_ text: String, style: IdeaStyle? = nil) {
        var base = IdeaStyle()
        base.fontSize = 15
        base.text = ""
        label = LabelRun(text, style: style ?? base)
    }
}

public struct MapNote: Codable, Equatable, Sendable {
    public var spans: [NoteSpan]
    public var text: String { spans.map { $0.label.text }.joined() }
    public init(_ spans: [NoteSpan]) { self.spans = spans }
    public init(_ text: String) { self.spans = [NoteSpan(text)] }
    var isValid: Bool {
        spans.count <= 50_000
            && spans.allSatisfy {
                (1...512).contains($0.label.size) && $0.label.family.utf8.count <= 1024
                    && ($0.link?.utf8.count ?? 0) <= 8192
            } && text.utf8.count <= 4_000_000
    }
}

public struct MapComment: Identifiable, Codable, Equatable, Sendable {
    public var id = UUID()
    public var text: String
    public var author: String
    public var date: Date
    public init(_ text: String, author: String = "", date: Date = .now) {
        self.text = text
        self.author = author
        self.date = date
    }
}

/// A localID is a label for a permission stored separately on this Mac.
/// Neither a link nor the contents of a document can grant access to a file.
public struct MapLink: Identifiable, Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case web, email, file, child, attachment, audio, unresolved
    }
    public var id = UUID()
    public var name: String
    public var kind: Kind
    public var address: String
    public var localID: UUID?
    public var resourceKey: String?
    public var seconds: Double?
    public var preview: Bool?
    public var fullScreen: Bool?
    public var autoplay: Bool?

    public init(
        name: String, kind: Kind, address: String = "", localID: UUID? = nil, resourceKey: String? = nil,
        seconds: Double? = nil
    ) {
        self.name = name
        self.kind = kind
        self.address = address
        self.localID = localID
        self.resourceKey = resourceKey
        self.seconds = seconds
    }

    public var externalURL: URL? {
        guard !address.isEmpty, address.utf8.count <= 8192,
            address.rangeOfCharacter(from: .whitespacesAndNewlines.union(.controlCharacters)) == nil
        else { return nil }
        switch kind {
        case .web:
            guard let url = URL(string: address), let scheme = url.scheme?.lowercased(),
                scheme == "https" || scheme == "http", let host = url.host, !host.isEmpty,
                url.user == nil, url.password == nil
            else { return nil }
            return url
        case .email:
            guard address.split(separator: "@", omittingEmptySubsequences: false).count == 2,
                !address.hasPrefix("@"), !address.hasSuffix("@"),
                address.rangeOfCharacter(from: CharacterSet(charactersIn: "?&#%:,;<>/\\\"")) == nil
            else { return nil }
            return URL(string: "mailto:" + address)
        default: return nil
        }
    }

    var isValid: Bool {
        guard !name.isEmpty, name.utf8.count <= 8192, address.utf8.count <= 8192,
            seconds.map({ (0...604800).contains($0) }) != false
        else { return false }
        switch kind {
        case .web, .email: return externalURL != nil && localID == nil && resourceKey == nil
        case .file, .child: return localID != nil && resourceKey == nil
        case .attachment, .audio:
            return localID == nil && resourceKey.map(ResourceName.valid) == true && Self.safe(name)
        case .unresolved: return localID == nil && resourceKey == nil
        }
    }

    public static func safe(_ name: String) -> Bool {
        !name.isEmpty && name.utf8.count <= 255 && !name.contains("/") && ResourceName.valid(name)
            && name.rangeOfCharacter(from: .controlCharacters) == nil
    }
}

public struct MapTag: Identifiable, Codable, Equatable, Sendable {
    public var id = UUID()
    public var name: String
    public var group: String
    public var color: String

    public init(name: String, group: String = "", color: String = "#177D83") {
        self.name = name
        self.group = group
        self.color = color
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && name.utf8.count <= 1024 && group.utf8.count <= 4096 && color.utf8.count <= 16
    }
    var deduplicationKey: [String] { [group.lowercased(), name.lowercased()] }
}

public enum TaskBadgeMode: String, CaseIterable, Sendable {
    case all = "All Tasks", timeMap = "Time Map Tasks Only", hidden = "Hide Task Badges"
    public func includes(_ task: PlanItem?) -> Bool {
        guard let task else { return false }
        switch self {
        case .all: return true
        case .timeMap: return task.kind == .task && task.inTimeMap
        case .hidden: return false
        }
    }
}

public enum DetailKind: String, Codable, CaseIterable, Sendable {
    case notes, comments, links, attachments, audio, tags, tasks
}

public struct IdeaContent: Codable, Equatable, Sendable {
    public var note: MapNote?
    public var comments: [MapComment] = []
    public var links: [MapLink] = []
    public var tagIDs: [UUID] = []
    public init() {}

    public var hasDetails: Bool { note != nil || !comments.isEmpty || !links.isEmpty || !tagIDs.isEmpty }
    public var indicators: [DetailKind] {
        var result: [DetailKind] = []
        if note != nil { result.append(.notes) }
        if !comments.isEmpty { result.append(.comments) }
        if links.contains(where: { $0.resourceKey == nil }) { result.append(.links) }
        if links.contains(where: { $0.kind == .attachment }) { result.append(.attachments) }
        if links.contains(where: { $0.kind == .audio }) { result.append(.audio) }
        if !tagIDs.isEmpty { result.append(.tags) }
        return result
    }
    func isValid(_ validTags: Set<UUID>) -> Bool {
        note?.isValid != false && tagIDs.count <= 4096 && links.count <= 4096 && comments.count <= 50_000
            && Set(tagIDs).count == tagIDs.count && tagIDs.allSatisfy(validTags.contains)
            && Set(links.map(\.id)).count == links.count && links.allSatisfy(\.isValid)
            && Set(comments.map(\.id)).count == comments.count
            && comments.allSatisfy {
                !$0.text.isEmpty && $0.text.utf8.count <= 1_000_000 && $0.author.utf8.count <= 4096
            }
    }
}

extension MindMap {
    func validTags() throws -> Set<UUID> {
        let ids = Set(tags.map(\.id))
        guard tags.count <= 4096, ids.count == tags.count, tags.allSatisfy(\.isValid),
            Set(tags.map(\.deduplicationKey)).count == tags.count
        else { throw MapError.invalidGraph }
        return ids
    }

    public mutating func update(tag: MapTag) throws {
        var list = tags
        guard tag.isValid,
            !list.contains(where: { $0.id != tag.id && $0.deduplicationKey == tag.deduplicationKey })
        else {
            throw MapError.invalidGraph
        }
        if let index = list.firstIndex(where: { $0.id == tag.id }) { list[index] = tag } else { list.append(tag) }
        tags = list
    }

    public mutating func setTag(_ id: UUID, on selection: Set<IdeaID>, enabled: Bool) throws {
        let tree = try index()
        let slots = selection.compactMap { tree.positions[$0] }
        guard slots.count == selection.count, tags.contains(where: { $0.id == id }) else {
            throw MapError.missingIdea
        }
        for i in slots {
            if enabled {
                if !ideas[i].content.tagIDs.contains(id) { ideas[i].content.tagIDs.append(id) }
            } else {
                ideas[i].content.tagIDs.removeAll { $0 == id }
            }
        }
    }

    public mutating func removeTag(_ id: UUID) {
        tags.removeAll { $0.id == id }
        for i in ideas.indices where ideas[i].content.tagIDs.contains(id) {
            ideas[i].content.tagIDs.removeAll { $0 == id }
        }
    }

    mutating func mergeTags(_ incoming: [MapTag]) -> [UUID: UUID] {
        var mapping = [UUID: UUID]()
        var names = Dictionary(uniqueKeysWithValues: tags.map { ($0.deduplicationKey, $0.id) })
        var ids = Set(tags.map(\.id))
        var list = tags
        for var tag in incoming {
            let old = tag.id
            if let known = names[tag.deduplicationKey] { mapping[old] = known; continue }
            if ids.contains(old) { tag.id = UUID() }
            ids.insert(tag.id)
            names[tag.deduplicationKey] = tag.id
            mapping[old] = tag.id
            list.append(tag)
        }
        tags = list
        return mapping
    }
}

extension MapFile {
    public static let attachmentLimit = 128 * 1024 * 1024

    @discardableResult
    public mutating func attach(
        _ data: Data, name: String, to owner: IdeaID, audio: Bool = false, seconds: Double? = nil
    ) throws -> MapLink {
        guard data.count <= Self.attachmentLimit else { throw MapError.limitExceeded }
        let key = mediaKey(for: data)
        let link = MapLink(name: name, kind: audio ? .audio : .attachment, resourceKey: key, seconds: seconds)
        guard link.isValid, !audio || !data.isEmpty else { throw MapError.invalidFile }
        try map.modify(owner) { $0.content.links.append(link) }
        resources[key] = data
        return link
    }
}
