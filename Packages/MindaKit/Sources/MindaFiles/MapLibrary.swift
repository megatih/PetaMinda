import CryptoKit
import Foundation
import MindaCore
import MindaRender

/// All storage names come from the app. Immutable item files can be added
/// before an atomic catalog swap. Never commit an index that refers to an
/// unfinished file. Revision checks cover other windows and other readers.
public actor MapLibrary {
    private let root: URL
    private var known = [UUID: LibraryEntry]()
    private func remember(_ index: LibraryIndex) -> LibraryIndex {
        known = Dictionary(uniqueKeysWithValues: index.entries.map { ($0.id, $0) })
        return index
    }
    public init(at directory: URL) { root = directory }

    public func index() throws -> LibraryIndex {
        remember(try access { try Self.index($0) })
    }

    public func add(_ capture: LibraryCapture, label: LibraryLabel, revision: Int) throws -> LibraryIndex {
        try access(writing: true) { dir in
            var index = try Self.index(dir, expected: revision)
            let item = LibraryEntry(
                id: UUID(), kind: capture.kind, label: try label.checked(), locked: capture.locked,
                size: capture.count, digest: Data(SHA256.hash(data: capture.bytes)))
            index.entries.append(item)
            try Self.commit(&index, in: dir, adding: capture.bytes)
            return remember(index)
        }
    }

    public func update(_ change: LibraryUpdate, revision: Int) throws -> LibraryIndex {
        try access(writing: true) { dir in
            var index = try Self.index(dir, expected: revision)
            let old = index
            try index.change(change)
            var data: Data?
            if case .duplicate(let id, _) = change, let entry = old.entry(id) {
                data = try Self.read(entry, in: dir)
            }
            if case .delete(let id) = change {
                let url = Self.location(id, in: dir)
                let exists = try Self.attributes(url, kind: .typeRegular) != nil
                try Self.commit(&index, in: dir)
                if exists {
                    do { try FileManager.default.removeItem(at: url) } catch {
                        try Self.save(old, in: dir)
                        throw error
                    }
                }
            } else {
                try Self.commit(&index, in: dir, adding: data)
            }
            return remember(index)
        }
    }

    public func open(_ id: UUID, password: String? = nil) throws -> LibraryCopy {
        let (entry, bytes) = try access { dir -> (LibraryEntry, Data) in
            guard let entry = try Self.index(dir).entry(id), !entry.trashed else { throw LibraryError.missing }
            return (entry, try Self.read(entry, in: dir))
        }
        try Task.checkCancellation()
        return try LibraryCopy(entry, bytes: bytes, password: password)
    }

    public func preview(_ id: UUID) throws -> Data? {
        guard let entry = try index().entry(id) else { throw LibraryError.missing }
        return try preview(entry)
    }

    /// Avoid parsing the whole catalog per row. Entries are immutable files
    /// checked against their digest in the validated catalog for this reader.
    public func preview(_ snapshot: LibraryEntry) throws -> Data? {
        if known[snapshot.id] != snapshot { _ = try index() }
        guard let entry = known[snapshot.id] else { throw LibraryError.missing }
        guard entry == snapshot else { throw LibraryError.stale }
        guard !entry.locked else { return nil }
        let bytes = try access { dir in try Self.read(entry, in: dir) }
        try Task.checkCancellation()
        let copy = try LibraryCopy(entry, bytes: bytes, password: nil)
        if entry.kind == .image { return try copy.artwork() }
        return try MapPreview(copy.file, longestSide: 600).png()
    }

    private func access<T>(writing: Bool = false, _ body: (URL) throws -> T) throws -> T {
        try Task.checkCancellation()
        guard root.isFileURL else { throw LibraryError.damaged }
        if try Self.attributes(root, kind: .typeDirectory) == nil {
            try FileManager.default.createDirectory(
                at: root, withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700])
        }
        var coordinationError: NSError?
        var result: Result<T, Error>?
        let coordinator = NSFileCoordinator()
        func perform(_ folder: URL) {
            result = Result {
                guard try Self.attributes(folder, kind: .typeDirectory) != nil else { throw LibraryError.damaged }
                return try body(folder)
            }
        }
        if writing {
            coordinator.coordinate(
                writingItemAt: root, options: .forMerging, error: &coordinationError, byAccessor: perform)
        } else {
            coordinator.coordinate(
                readingItemAt: root, options: .withoutChanges, error: &coordinationError, byAccessor: perform)
        }
        if let coordinationError { throw coordinationError }
        guard let result else { throw LibraryError.damaged }
        return try result.get()
    }

    private static let catalogLimit = 16 * 1024 * 1024
    private static func attributes(_ url: URL, kind: FileAttributeType) throws -> [FileAttributeKey: Any]? {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
            guard attributes[.type] as? FileAttributeType == kind else { throw LibraryError.damaged }
            return attributes
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }
    }
    private static func location(_ id: UUID, in root: URL) -> URL { root.appending(path: id.uuidString + ".item") }
    private static func readBytes(_ url: URL, limit: Int) throws -> Data? {
        guard let info = try attributes(url, kind: .typeRegular) else { return nil }
        guard let size = info[.size] as? Int, size <= limit else { throw LibraryError.damaged }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let bytes = try handle.read(upToCount: limit + 1), bytes.count == size else {
            throw LibraryError.damaged
        }
        return bytes
    }
    private static func index(_ root: URL, expected: Int? = nil) throws -> LibraryIndex {
        let index: LibraryIndex
        if let bytes = try readBytes(root.appending(path: "Index.json"), limit: catalogLimit) {
            guard let payload = try? JSONDecoder().decode(LibraryIndex.self, from: bytes) else {
                throw LibraryError.damaged
            }
            try payload.validate()
            index = payload
        } else {
            let files = try FileManager.default.contentsOfDirectory(atPath: root.path(percentEncoded: false))
            guard !files.contains(where: { $0.hasSuffix(".item") }) else { throw LibraryError.damaged }
            index = LibraryIndex()
        }
        if let expected, index.revision != expected { throw LibraryError.stale }
        return index
    }
    private static func read(_ entry: LibraryEntry, in root: URL) throws -> Data {
        guard let data = try readBytes(location(entry.id, in: root), limit: entry.size), data.count == entry.size,
            Data(SHA256.hash(data: data)) == entry.digest
        else { throw LibraryError.damaged }
        return data
    }
    private static func commit(_ index: inout LibraryIndex, in root: URL, adding: Data? = nil) throws {
        index.revision += 1
        try index.validate()
        try Task.checkCancellation()
        if let adding, let last = index.entries.last {
            let destination = location(last.id, in: root)
            guard try attributes(destination, kind: .typeRegular) == nil else { throw LibraryError.duplicate }
            // Persist an empty index first so an interrupted initial write
            // cannot be confused with loss of an existing catalog.
            if index.revision == 1 { try save(LibraryIndex(), in: root) }
            try adding.write(to: destination, options: .atomic)
            do {
                try Task.checkCancellation()
                try save(index, in: root)
            } catch {
                try? FileManager.default.removeItem(at: destination)
                throw error
            }
        } else {
            try save(index, in: root)
        }
    }
    private static func save(_ index: LibraryIndex, in root: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let json = try encoder.encode(index)
        guard json.count <= catalogLimit else { throw MapError.limitExceeded }
        try json.write(to: root.appending(path: "Index.json"), options: .atomic)
    }
}
