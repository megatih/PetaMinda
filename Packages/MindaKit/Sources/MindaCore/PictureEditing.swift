import CoreGraphics
import Foundation

/// Plain-text credit for a single media item, independent of the enclosing document.
public struct ArtCredit: Codable, Equatable, Hashable, Sendable {
    public let title: String
    public let alternative: String
    public let notice: String

    public init(title: String, alternative: String, notice: String) {
        self.title = title
        self.alternative = alternative
        self.notice = notice
    }

    var isValid: Bool {
        !title.isEmpty && title.utf8.count <= 512 && alternative.utf8.count <= 4096
            && !notice.isEmpty && notice.utf8.count <= 8192
    }
}

extension MapFile {
    /// An example's text can outlive its cover picture. Keep that credit,
    /// plus credits for pictures still in use, independent of filenames.
    public var contentCredits: [String] {
        var notices = Set<String>()
        if let name = map.metadata["example"], !name.isEmpty,
            map.metadata["license"] == "CC BY-SA 4.0",
            let notice = map.metadata["credit"], notice.utf8.count <= 8192,
            !notice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        {
            notices.insert(notice)
        }
        if !map.artworkCredits.isEmpty {
            let keys = referencedKeys
            for (key, credit) in map.artworkCredits where keys.contains(key) {
                notices.insert(credit.notice)
            }
        }
        return notices.sorted()
    }
}

public struct MapBackdrop: Codable, Equatable, Sendable {
    public enum SizeMode: String, Codable, CaseIterable, Sendable { case fit, fill, stretch, tile }
    public var key: String
    public var mode = SizeMode.fill
    public var opacity: CGFloat = 0.24
    public var tileSize: CGFloat = 240
    public init(key: String) { self.key = key }
    var isValid: Bool {
        ResourceName.valid(key) && (0...1).contains(opacity) && (16...8192).contains(tileSize)
    }
}

public enum PicturePlacement: Equatable, Sendable {
    case attached(IdeaID), floating(CGPoint), replace(String), idea(IdeaID), icons(Set<IdeaID>), background
}

extension Idea {
    public static let iconNamespace = "com.thinkbuzan.i18n.iconlibrary.icons."
    private static func unqualified(_ value: String) -> String {
        value.hasPrefix(iconNamespace) ? String(value.dropFirst(iconNamespace.count)) : value
    }
    public func hasIcon(_ key: String) -> Bool {
        let simple = Self.unqualified(key)
        return icons.contains { Self.unqualified($0) == simple }
    }
    mutating func removeIcon(_ key: String) {
        let simple = Self.unqualified(key)
        icons.removeAll { Self.unqualified($0) == simple }
    }
    public static func customIconKey(_ value: String) -> String? {
        value.hasPrefix("local:") ? String(value.dropFirst(6)) : nil
    }
    static func validIcon(_ value: String) -> Bool {
        guard !value.isEmpty, value.utf8.count <= 1024 else { return false }
        if let key = customIconKey(value) { return ResourceName.valid(key) }
        if value.hasPrefix("emoji:") {
            let glyph = value.dropFirst(6)
            return glyph.utf8.count <= 128 && glyph.count == 1 && glyph.first?.isWhitespace == false
        }
        return true
    }
}

extension MindMap {
    public func picture(_ id: String) -> Picture? { pictures.first { $0.id == id } }
    public mutating func modifyPicture(_ id: String, _ body: (inout Picture) throws -> Void) throws {
        guard let slot = pictures.firstIndex(where: { $0.id == id }) else { throw MapError.missingIdea }
        try body(&pictures[slot])
    }
    public mutating func deletePicture(_ id: String) throws {
        guard let slot = pictures.firstIndex(where: { $0.id == id }) else { throw MapError.missingIdea }
        pictures.remove(at: slot)
    }

    public mutating func toggleIcon(_ key: String, on ids: Set<IdeaID>) throws {
        guard Idea.validIcon(key) else { throw MapError.invalidGraph }
        let tree = try index()
        let targets = ids.compactMap { tree.positions[$0] }
        guard !targets.isEmpty, targets.count == ids.count else { throw MapError.missingIdea }
        let remove = targets.allSatisfy { ideas[$0].hasIcon(key) }
        for slot in targets {
            if remove {
                ideas[slot].removeIcon(key)
            } else if !ideas[slot].hasIcon(key) {
                ideas[slot].icons.append(key)
            }
        }
    }
}

extension MapFile {
    public func mediaKey(for data: Data) -> String {
        resources.first { $0.key.hasPrefix("media/") && $0.value == data }?.key ?? "media/" + UUID().uuidString
    }

    @discardableResult
    public mutating func insertPicture(
        _ data: Data, size: CGSize, placement: PicturePlacement, preferredWidth: CGFloat = 160,
        credit: ArtCredit? = nil
    ) throws -> String? {
        guard credit?.isValid != false else { throw MapError.invalidFile }
        guard size.isMapSize, size.width > 0, size.height > 0, !data.isEmpty,
            (1...10000).contains(preferredWidth)
        else { throw MapError.invalidFile }
        guard data.count <= Self.attachmentLimit else { throw MapError.limitExceeded }
        let key = mediaKey(for: data)
        let factor = min(preferredWidth / max(size.width, size.height), 1)
        let display = CGSize(width: max(1, size.width * factor), height: max(1, size.height * factor))
        var image = Picture(owner: nil, key: key, frame: CGRect(origin: .zero, size: display))
        let provenance = credit ?? map.artworkCredits[key]
        image.alternateText = provenance?.alternative
        var id: String?
        switch placement {
        case .attached(let owner):
            guard let base = map.idea(owner) else { throw MapError.missingIdea }
            image.owner = owner
            if base.kind == .branch {
                image.relative = true
                image.frame.origin = CGPoint(x: 0.58, y: display.height / 2 + 28 + base.style.fontSize)
            } else {
                image.frame.origin = CGPoint(x: (base.size.width - display.width) / 2, y: -display.height - 16)
            }
            map.pictures.append(image)
            id = image.id
        case .floating(let location):
            guard location.isMapPoint else { throw MapError.invalidGraph }
            image.frame.origin = CGPoint(x: location.x - display.width / 2, y: location.y - display.height / 2)
            map.pictures.append(image)
            id = image.id
        case .replace(let target):
            try map.modifyPicture(target) {
                $0.key = key
                $0.editor = nil
                $0.workbook = nil
                $0.sourceKey = nil
                $0.alternateText = provenance?.alternative
            }
            id = target
        case .idea(let owner):
            try map.modify(owner) {
                guard $0.kind == .central || $0.kind == .box else { throw MapError.invalidGraph }
                $0.imageKey = key
            }
        case .background: map.backdrop = MapBackdrop(key: key)
        case .icons(let selection): try map.toggleIcon("local:" + key, on: selection)
        }
        resources[key] = data
        if let credit { map.artworkCredits[key] = credit }
        return id
    }
}

extension Picture {
    public mutating func move(by delta: CGSize) {
        if relative && owner != nil {
            offset = offset.offset(by: delta)
        } else {
            frame.origin = frame.origin.offset(by: delta)
        }
    }

    public mutating func resize(to size: CGSize) {
        if !relative || owner == nil {
            frame.origin.x += (frame.width - size.width) / 2
            frame.origin.y += (frame.height - size.height) / 2
        }
        frame.size = size
    }
}
