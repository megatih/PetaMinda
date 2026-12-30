import CoreGraphics
import Foundation
import MindaCore
import MindaRender
import MindaGeometry

/// Capture only the chosen scope. Apply the travel-copy rules to strip
/// unused media, computer-specific permissions and references outside it.
public struct LibraryCapture: Sendable {
    public static let byteLimit = 256 * 1024 * 1024
    public let kind: LibraryKind
    public let locked: Bool
    public let disconnected: Bool
    let bytes: Data
    public var count: Int { bytes.count }

    public init(template file: MapFile, key: DocumentKey? = nil) throws {
        try self.init(file, kind: .template, key: key)
    }
    public init(part file: MapFile, selection: Set<IdeaID>, key: DocumentKey? = nil) throws {
        let fragment = try MapFragment(file, ids: selection)
        try self.init(MapFile(map: fragment.map, resources: fragment.resources), kind: .part, key: key)
    }
    public init(image: Data, credit: ArtCredit? = nil, key: DocumentKey? = nil) throws {
        guard image.count <= MapFile.attachmentLimit, let source = MapImage.decode(image) else {
            throw MapError.invalidFile
        }
        var file = MapFile(map: MindMap(title: "", id: "art"))
        try file.insertPicture(
            image, size: CGSize(width: source.width, height: source.height), placement: .idea("art"),
            credit: credit)
        try self.init(file, kind: .image, key: key)
    }
    private init(_ file: MapFile, kind: LibraryKind, key: DocumentKey?) throws {
        try Task.checkCancellation()
        let copy = try TravelPack.write(file)
        self.kind = kind
        locked = key != nil
        disconnected = copy.notices.contains(.disconnected)
        if let key {
            bytes = try ProtectedMap(TravelPack.read(copy.data), key: key).bytes
        } else {
            bytes = copy.data
        }
        guard bytes.count <= Self.byteLimit else { throw MapError.limitExceeded }
    }
}

public struct LibraryCopy: Sendable {
    public let kind: LibraryKind
    public let file: MapFile
    public let key: DocumentKey?
    private let storedPart: MapFragment?

    init(_ entry: LibraryEntry, bytes: Data, password: String?) throws {
        self.kind = entry.kind
        var snapshot: MapFile
        if entry.locked {
            guard let password else { throw ProtectionError.locked }
            let protected = try ProtectedMap(document: bytes)
            let unlocked = try protected.unlock(password: password)
            snapshot = unlocked.file
            key = unlocked.key
        } else {
            snapshot = try TravelPack.read(bytes)
            key = nil
        }
        guard snapshot.map.ideas.allSatisfy({ $0.content.links.allSatisfy { $0.localID == nil } }),
            snapshot.referencedKeys == Set(snapshot.resources.keys)
        else { throw LibraryError.damaged }
        snapshot.map.id = UUID()
        if kind == .part {
            storedPart = try MapFragment(snapshot, ids: Set(snapshot.map.index().roots))
            try Self.fitHeadings(&snapshot)
        } else {
            storedPart = nil
        }
        file = snapshot
        if kind == .image { _ = try artwork() }
    }

    public var artworkCredit: ArtCredit? {
        guard kind == .image, let key = file.map.ideas.first?.imageKey else { return nil }
        return file.map.artworkCredits[key]
    }

    public func artwork() throws -> Data {
        guard kind == .image else { throw LibraryError.wrongKind }
        guard file.map.ideas.count == 1, let key = file.map.ideas.first?.imageKey,
            let bytes = file.resources[key], MapImage.decode(bytes) != nil
        else { throw LibraryError.damaged }
        return bytes
    }
    public func fragment(floating: Bool = false) throws -> MapFragment {
        guard let storedPart else { throw LibraryError.wrongKind }
        return floating ? try MapFragment(file, ids: Set(file.map.index().roots)) : storedPart
    }

    /// A severed branch has no incoming line for its label. Supply a central
    /// heading only when the part stands on its own. Preserve the stored
    /// geometry for insertion into another branch.
    private static func fitHeadings(_ file: inout MapFile) throws {
        var map = file.map
        let tree = try map.index()
        let titles = try MapScene.measuredLabels(map)
        var detached = Set<IdeaID>()
        for id in tree.roots {
            guard let i = tree.positions[id], map.ideas[i].kind == .branch else { continue }
            let node = map.ideas[i]
            let text = titles[id] ?? .zero
            let badges = (node.iconSize ?? 24) + 4
            map.ideas[i].kind = .central
            map.ideas[i].size = CGSize(
                width: max(110, text.width + 40 + badges * CGFloat(node.icons.count)),
                height: max(60, text.height + 30, badges + 20))
            map.ideas[i].labelOffset = nil
            map.ideas[i].isHidden = false
            detached.insert(id)
        }
        guard !detached.isEmpty else { return }
        let saved = map.arrangement
        map.arrangement.balanced = false
        try map.arrange(from: detached, measuring: titles)
        map.arrangement = saved
        if tree.roots.count > 1 {
            var ranges = [IdeaID: CGRect]()
            for id in tree.traversal.reversed() {
                guard let i = tree.positions[id] else { continue }
                let idea = map.ideas[i]
                let size = BoxGeometry(idea).envelope.size
                let area = CGRect(
                    x: idea.position.x - size.width / 2, y: idea.position.y - size.height / 2, width: size.width,
                    height: size.height)
                let bounds = (ranges[id] ?? .null).union(
                    area.insetBy(dx: -10, dy: -max(26, (titles[id]?.height ?? 0) + 8)))
                ranges[id] = bounds
                if let parent = idea.parent { ranges[parent] = (ranges[parent] ?? .null).union(bounds) }
            }
            var shifts = [IdeaID: CGSize]()
            var bottom = CGFloat.zero
            for id in tree.roots {
                guard let area = ranges[id] else { continue }
                shifts[id] = CGSize(width: 0, height: bottom - area.minY)
                bottom += area.height + 36
            }
            if !shifts.isEmpty { try map.translateSubtrees(shifts) }
        }
        file.map = map
        try file.validate()
    }
}
