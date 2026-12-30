import CryptoKit
import Foundation
import MindaCore

public enum LibraryError: LocalizedError, Equatable, Sendable {
    case stale, name, folder, duplicate, inUse, damaged, wrongKind, missing
    public var errorDescription: String? {
        switch self {
        case .stale: "The library changed. Refresh it and try again."
        case .name: "Choose a name up to 120 characters and a description up to 1,000 characters."
        case .folder: "Choose an existing top-level folder for a subfolder."
        case .duplicate: "A folder with this name already exists here."
        case .inUse: "Move this item to the Trash before deleting it permanently."
        case .damaged: "This library file is missing or damaged. Restore a copy from a backup."
        case .wrongKind: "Choose the right type of library item for this action."
        case .missing: "This library item is no longer available."
        }
    }
}

public enum LibraryKind: String, Codable, CaseIterable, Sendable {
    case template, part, image
    public var title: String {
        switch self {
        case .template: "Template";
        case .part: "Map Part";
        case .image: "Image"
        }
    }
    public var plural: String {
        switch self {
        case .template: "Templates";
        case .part: "Map Parts";
        case .image: "Images"
        }
    }
    public var symbol: String {
        switch self {
        case .template: "doc.on.doc";
        case .part: "point.3.connected.trianglepath.dotted";
        case .image: "photo"
        }
    }
}

public enum LibraryScope: Hashable, Sendable {
    case all, favorites, trash, kind(LibraryKind), folder(UUID)
}

public struct LibraryLabel: Codable, Equatable, Sendable {
    public var name: String
    public var notes: String
    public var folder: UUID?
    public init(_ name: String, notes: String = "", folder: UUID? = nil) {
        self.name = name
        self.notes = notes
        self.folder = folder
    }
    func checked() throws -> Self {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.utf8.count <= 512, name.count <= 120, notes.utf8.count <= 4096,
            notes.count <= 1000,
            name.rangeOfCharacter(from: .controlCharacters) == nil
        else { throw LibraryError.name }
        return LibraryLabel(name, notes: notes, folder: folder)
    }
}

public struct LibraryFolder: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let name: String
    public internal(set) var parent: UUID?
}

public struct LibraryEntry: Identifiable, Codable, Sendable, Equatable {
    public internal(set) var id: UUID
    public let kind: LibraryKind
    public internal(set) var label: LibraryLabel
    public var name: String { label.name }
    public var folder: UUID? { label.folder }
    public internal(set) var favorite = false
    public internal(set) var trashed = false
    public let locked: Bool
    public internal(set) var created = Date()
    public internal(set) var modified = Date()
    public let size: Int
    let digest: Data
}

public enum LibraryUpdate: Sendable {
    case folder(UUID, String, UUID?)
    case removeFolder(UUID)
    case label(UUID, LibraryLabel)
    case favorite(UUID, Bool)
    case trash(UUID, Bool)
    case duplicate(UUID, String)
    case delete(UUID)
}

public struct LibraryIndex: Codable, Sendable, Equatable {
    var version = 1
    public internal(set) var revision = 0
    public internal(set) var entries = [LibraryEntry]()
    public internal(set) var folders = [LibraryFolder]()
    public init() {}

    public func entry(_ id: UUID) -> LibraryEntry? { entries.first { $0.id == id } }
    public func folder(_ id: UUID?) -> LibraryFolder? { folders.first { $0.id == id } }
    public func path(_ id: UUID?) -> String {
        guard let leaf = folder(id) else { return "" }
        if let root = folder(leaf.parent) { return root.name + " / " + leaf.name }
        return leaf.name
    }
    public var orderedFolders: [LibraryFolder] {
        let roots = folders.filter { $0.parent == nil }.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        let nested = Dictionary(
            grouping: folders.compactMap { item in item.parent.map { ($0, item) } }, by: { $0.0 })
        return roots.flatMap { root in
            [root]
                + (nested[root.id] ?? []).map { $0.1 }.sorted {
                    $0.name.localizedStandardCompare($1.name) == .orderedAscending
                }
        }
    }
    public func results(_ scope: LibraryScope, query: String, byName: Bool = false) -> [LibraryEntry] {
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        let set = Dictionary(uniqueKeysWithValues: folders.map { ($0.id, $0) })
        return entries.filter { item in
            guard item.trashed == (scope == .trash) else { return false }
            switch scope {
            case .all, .trash: break
            case .favorites: guard item.favorite else { return false }
            case .kind(let kind): guard kind == item.kind else { return false }
            case .folder(let id):
                guard item.folder == id || item.folder.flatMap({ set[$0] })?.parent == id else { return false }
            }
            guard !terms.isEmpty else { return true }
            let words = [item.name, item.label.notes, item.kind.title, path(item.folder)].joined(separator: " ")
            return terms.allSatisfy { words.localizedStandardContains($0) }
        }.sorted { a, b in
            if byName {
                let order = a.name.localizedStandardCompare(b.name)
                if order != .orderedSame { return order == .orderedAscending }
            }
            return a.modified > b.modified
        }
    }

    func validate() throws {
        guard version == 1 else { throw MapError.unsupportedVersion }
        guard entries.count <= 10000, folders.count <= 500, revision >= 0, revision < Int.max else {
            throw MapError.limitExceeded
        }
        let parents = Set(folders.filter { $0.parent == nil }.map(\.id))
        let ids = Set(folders.map(\.id))
        guard ids.count == folders.count, Set(entries.map(\.id)).count == entries.count else {
            throw LibraryError.damaged
        }
        var names = Set<String>()
        for group in folders {
            if let parent = group.parent, !parents.contains(parent) { throw LibraryError.folder }
            let text = try LibraryLabel(group.name).checked().name
            guard text == group.name else { throw LibraryError.name }
            let key = text.folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "en_US_POSIX"))
            guard names.insert((group.parent?.uuidString ?? "") + "/" + key).inserted else {
                throw LibraryError.duplicate
            }
        }
        for item in entries {
            if let folder = item.folder, !ids.contains(folder) { throw LibraryError.folder }
            guard try item.label.checked() == item.label, (1...LibraryCapture.byteLimit).contains(item.size),
                item.digest.count == SHA256.byteCount
            else { throw LibraryError.damaged }
        }
    }

    mutating func change(_ update: LibraryUpdate) throws {
        func index(_ id: UUID) throws -> Int {
            guard let i = entries.firstIndex(where: { $0.id == id }) else { throw LibraryError.missing }
            return i
        }
        switch update {
        case .folder(let id, let name, let parent):
            let value = LibraryFolder(id: id, name: try LibraryLabel(name).checked().name, parent: parent)
            if let i = folders.firstIndex(where: { $0.id == id }) {
                folders[i] = value
            } else {
                folders.append(value)
            }
        case .removeFolder(let id):
            guard let group = folder(id) else { throw LibraryError.missing }
            folders.removeAll { $0.id == id }
            for i in folders.indices where folders[i].parent == id { folders[i].parent = group.parent }
            for i in entries.indices where entries[i].folder == id { entries[i].label.folder = group.parent }
        case .label(let id, let label):
            let i = try index(id)
            entries[i].label = try label.checked()
            entries[i].modified = Date()
        case .favorite(let id, let value): entries[try index(id)].favorite = value
        case .trash(let id, let value): entries[try index(id)].trashed = value
        case .duplicate(let id, let name):
            var item = entries[try index(id)]
            guard !item.trashed else { throw LibraryError.missing }
            item.id = UUID()
            item.label.name = try LibraryLabel(name).checked().name
            item.favorite = false
            item.created = Date()
            item.modified = item.created
            entries.append(item)
        case .delete(let id):
            let i = try index(id)
            guard entries[i].trashed else { throw LibraryError.inUse }
            entries.remove(at: i)
        }
    }
}
