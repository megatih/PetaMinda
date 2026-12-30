import AppKit
import MindaCore
import MindaFiles

protocol RecentSource: AnyObject {
    var urls: [URL] { get }
    func note(_ url: URL)
    func clear()
}

private final class SystemRecentSource: RecentSource {
    var urls: [URL] { NSDocumentController.shared.recentDocumentURLs }
    func note(_ url: URL) { NSDocumentController.shared.noteNewRecentDocumentURL(url) }
    func clear() { NSDocumentController.shared.clearRecentDocuments(nil) }
}

nonisolated enum HistoryIssue: LocalizedError, Equatable {
    case changed, missing
    var errorDescription: String? {
        switch self {
        case .changed: "The list changed. Review the updated list and try again."
        case .missing: "This local version is no longer available."
        }
    }
}

@Observable final class RecentHistory {
    private let source: any RecentSource
    private(set) var files = [URL]()
    private var snapshot = [URL]()
    init(source: (any RecentSource)? = nil) {
        self.source = source ?? SystemRecentSource()
        // Creating an app scene can precede SwiftUI's installation of
        // its document controller. Query AppKit only when the window is active.
        if source != nil { refresh() }
    }
    func refresh() {
        snapshot = source.urls
        files = snapshot.filter(\.isFileURL)
    }
    func remove(_ url: URL) throws {
        guard snapshot == source.urls, files.contains(url) else { refresh(); throw HistoryIssue.changed }
        // AppKit offers Clear and Note rather than a per-item removal
        // method. Rebuild only the confirmed snapshot, most recent last.
        let keep = snapshot.filter { $0 != url }
        source.clear()
        for url in keep.reversed() { source.note(url) }
        refresh()
    }
    func clear() throws {
        guard snapshot == source.urls else { refresh(); throw HistoryIssue.changed }
        source.clear()
        refresh()
    }
}

nonisolated struct DiskRevision: Identifiable, Sendable {
    var id: URL { location }
    let source: URL
    private let location: URL
    let date: Date?
    let current: Bool
    let conflict: Bool

    @concurrent static func list(_ url: URL) async throws -> [Self] {
        try Task.checkCancellation()
        guard url.isFileURL else { throw HistoryIssue.missing }
        return try LocalFiles.access(url) {
            var fresh = url
            fresh.removeAllCachedResourceValues()
            let properties = try fresh.resourceValues(forKeys: [
                .isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey,
            ])
            guard properties.isDirectory == true, properties.isSymbolicLink != true else {
                throw HistoryIssue.missing
            }
            let current = Self(
                source: url, location: url, date: properties.contentModificationDate, current: true,
                conflict: false)
            let earlier = NSFileVersion.otherVersionsOfItem(at: url) ?? []
            var seen = Set([url])
            let local = earlier.compactMap { version -> Self? in
                guard version.hasLocalContents, version.url.isFileURL, seen.insert(version.url).inserted else {
                    return nil
                }
                return Self(
                    source: url, location: version.url, date: version.modificationDate, current: false,
                    conflict: version.isConflict)
            }
            return [current] + local.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
        }
    }

    @concurrent private func read() async throws -> MapSnapshot {
        try Task.checkCancellation()
        return try LocalFiles.access(source) {
            let coordinator = NSFileCoordinator()
            var coordination: NSError?
            var result: Result<MapSnapshot, Error>?
            coordinator.coordinate(readingItemAt: location, options: .withoutChanges, error: &coordination) {
                url in
                result = Result {
                    var fresh = url
                    fresh.removeAllCachedResourceValues()
                    let values = try fresh.resourceValues(forKeys: [
                        .isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey,
                    ])
                    guard values.isDirectory == true, values.isSymbolicLink != true else {
                        throw HistoryIssue.missing
                    }
                    if current && date != values.contentModificationDate { throw HistoryIssue.changed }
                    return try MapSnapshot.read(FileWrapper(url: url))
                }
            }
            if let coordination { throw coordination }
            guard let result else { throw HistoryIssue.missing }
            return try result.get()
        }
    }

    @MainActor func copy() async throws -> MapDocument {
        let snapshot = try await read()
        try Task.checkCancellation()
        switch snapshot {
        case .plain(var value):
            value.map.id = UUID()
            return MapDocument(value, importedFrom: source)
        case .protected(let locked):
            return MapDocument(protectedVersion: locked, source: source)
        }
    }
}
