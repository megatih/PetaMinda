import Foundation
import MindaCore
import MindaFiles
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    nonisolated static let petaMinda = UTType(
        exportedAs: "io.github.megatih.petaminda.map", conformingTo: .package
    )
}

nonisolated enum MapSnapshot: Sendable {
    case plain(MapFile)
    case protected(ProtectedMap)

    static func read(_ wrapper: FileWrapper) throws -> Self {
        if let data = try ProtectedMap.native(in: wrapper) { return .protected(data) }
        return .plain(try NativePackage.decode(wrapper))
    }

    func wrapper() throws -> FileWrapper {
        switch self {
        case .plain(let file): try MapDocument.package(file)
        case .protected(let data): try data.package()
        }
    }

    @concurrent static func seal(_ file: MapFile, key: DocumentKey) async throws -> ProtectedMap {
        try ProtectedMap(file, key: key)
    }
    @concurrent static func open(_ data: ProtectedMap, password: String) async throws -> ProtectedMap.Unlocked {
        try data.unlock(password: password)
    }
    @concurrent static func change(_ key: DocumentKey?, current: String, new: String?, confirmation: String)
        async throws -> DocumentKey?
    {
        if let new, new != confirmation { throw ProtectionError.confirmation }
        if let key { try key.verify(current) }
        if let new { return try DocumentKey(password: new) }
        guard key != nil else { throw ProtectionError.password }
        return nil
    }
}

/// File coordination, version management, autosave and native document windows are owned by SwiftUI.
@Observable
final class MapDocument: SwiftUI.Document {
    nonisolated static let readableContentTypes: [UTType] = [.petaMinda]
    private(set) var file: MapFile
    private(set) var revision = 0
    private(set) var awaitingRead: Bool
    private(set) var key: DocumentKey?
    private var locked: ProtectedMap?
    private var copyOnUnlock = false
    @ObservationIgnored private(set) weak var recentUndo: UndoSnapshot?
    @ObservationIgnored private var historyID = UUID()
    var isLocked: Bool { locked != nil }
    var hasPassword: Bool { locked != nil || key != nil }
    /// Transient overwrite protection only. Never serialized into a native package.
    let importedFrom: URL?

    nonisolated init(
        _ file: MapFile = MapFile(), importedFrom: URL? = nil, key: DocumentKey? = nil, awaitingRead: Bool = false
    ) {
        self._awaitingRead = awaitingRead
        self._key = key
        self.importedFrom = importedFrom
        self._file = file
    }

    convenience init(protectedVersion: ProtectedMap, source: URL) {
        self.init(importedFrom: source)
        locked = protectedVersion
        copyOnUnlock = true
    }

    nonisolated func reader(configuration: sending ReadConfiguration)
        -> sending FileWrapperDocumentReader<MapSnapshot>
    {
        FileWrapperDocumentReader(configuration) { wrapper in
            try MapSnapshot.read(wrapper)
        }
    }

    nonisolated func writer(configuration: sending WriteConfiguration)
        -> sending FileWrapperDocumentWriter<MapSnapshot>
    {
        FileWrapperDocumentWriter(configuration) { value, _ in
            try value.wrapper()
        }
    }

    nonisolated static func package(_ value: MapFile) throws -> FileWrapper {
        let preview: Data?
        do {
            preview = try value.map.metadata["model"] == nil ? MapScene(value).png() : MapPreview(value).png()
        } catch MapError.limitExceeded {
            preview = nil
        }
        return try NativePackage.encode(value, preview: preview)
    }

    func snapshot(contentType: UTType) async throws -> sending MapSnapshot {
        if let locked { return .protected(locked) }
        if let key { return .protected(try await MapSnapshot.seal(file, key: key)) }
        return .plain(file)
    }

    func apply(snapshot: sending MapSnapshot, previous: sending MapSnapshot?) async throws {
        switch snapshot {
        case .plain(let value):
            try value.validate()
            file = value
            locked = nil
        case .protected(let data):
            file = MapFile()
            key = nil
            locked = data
        }
        awaitingRead = false
        invalidateHistory()
        revision += 1
    }

    func unlock(_ password: String) async throws {
        guard let locked else { throw LocalIssue.stale }
        let before = revision
        let result = try await MapSnapshot.open(locked, password: password)
        try Task.checkCancellation()
        guard before == revision else { throw LocalIssue.stale }
        key = result.key
        file = result.file
        if copyOnUnlock { file.map.id = UUID(); copyOnUnlock = false }
        self.locked = nil
        revision += 1
    }

    func lock(undo: UndoManager?) async throws {
        guard let key, !isLocked else { throw LocalIssue.stale }
        let before = revision
        let data = try await MapSnapshot.seal(file, key: key)
        try Task.checkCancellation()
        guard before == revision else { throw LocalIssue.stale }
        undo?.removeAllActions()
        invalidateHistory()
        locked = data
        file = MapFile()
        self.key = nil
        revision += 1
    }

    /// Password changes are irreversible. Mark the owning Mac document dirty
    /// without keeping an earlier key or plaintext state in its undo stack.
    func changeProtection(
        current: String = "", new: String?, confirmation: String = "", revision expected: Int,
        changed: () -> Void
    ) async throws {
        guard !isLocked else { throw ProtectionError.locked }
        guard revision == expected else { throw LocalIssue.stale }
        let replacement = try await MapSnapshot.change(key, current: current, new: new, confirmation: confirmation)
        try Task.checkCancellation()
        guard revision == expected else { throw LocalIssue.stale }
        key = replacement
        revision += 1
        changed()
    }

    func edit(_ name: String, undo: UndoManager?, _ mutation: (inout MapFile) throws -> Void) throws {
        guard !isLocked else { throw ProtectionError.locked }
        guard !awaitingRead else { throw LocalIssue.stale }
        let changed = try file.edited(mutation)
        guard changed != file else { return }
        replace(with: changed, name: name, undo: undo)
    }

    private func invalidateHistory() {
        recentUndo = nil
        historyID = UUID()
    }

    private func replace(
        with next: MapFile, name: String, undo: UndoManager?, destination: UUID = UUID()
    ) {
        guard !isLocked else { return }
        if let undo, undo.isUndoRegistrationEnabled {
            let original = historyID
            let restore = UndoSnapshot(file, sharing: recentUndo)
            recentUndo = restore
            undo.registerUndo(withTarget: self) { [weak undo] document in
                // A replacement or lock may invalidate actions in another window.
                guard document.historyID == destination else { return }
                document.replace(with: restore.file, name: name, undo: undo, destination: original)
            }
            undo.setActionName(name)
        }
        historyID = destination
        file = next
        revision += 1
    }
}
