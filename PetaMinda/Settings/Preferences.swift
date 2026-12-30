import AppKit
import Foundation
import MindaCore
import SwiftUI

nonisolated enum LaunchChoice: String, Codable, Sendable {
    case welcome, blank
}

nonisolated struct AuthoringOptions: Codable, Equatable, Sendable {
    var launch: LaunchChoice = .welcome
    var showOutline = false
    var showInspector = false
    var showOverview = false
    var showGrid = false
    var showPins = true
    var showControls = false
    var showFolds = false
    var showOrder = false
    var centerSelection = false
    var automatic = false
    var snap = false
    var grid: CGFloat = 20
    var imageAsIdea = false
    var proofread = false
    var correct = false
    var language = ""
    var author = ""
    var valid: Bool {
        (2...1000).contains(grid) && author.count <= 100 && author.utf8.count <= 480
            && language.utf8.count < 128 && author.rangeOfCharacter(from: .controlCharacters) == nil
            && language.rangeOfCharacter(from: .controlCharacters) == nil
    }
}

@Observable final class Preferences {
    static let shared = Preferences()
    nonisolated static let key = "AuthoringOptionsV1"
    private let defaults: UserDefaults
    let folder: StartFolder
    private static let smoothKey = "SmoothSpatialEdges"
    private static let platesKey = "TranslucentSpatialLabels"
    var smoothEdges: Bool { didSet { defaults.set(smoothEdges, forKey: Self.smoothKey) } }
    var translucentLabels: Bool { didSet { defaults.set(translucentLabels, forKey: Self.platesKey) } }
    var value: AuthoringOptions {
        didSet {
            guard value != oldValue else { return }
            guard value.valid, let bytes = try? JSONEncoder().encode(value) else { value = oldValue; return }
            defaults.set(bytes, forKey: Self.key)
        }
    }

    init(_ defaults: UserDefaults = DesignStore.domain) {
        self.defaults = defaults
        self.folder = StartFolder(defaults)
        self.smoothEdges = defaults.object(forKey: Self.smoothKey) as? Bool ?? true
        self.translucentLabels = defaults.object(forKey: Self.platesKey) as? Bool ?? true
        self.value = Self.load(defaults)
    }
    private nonisolated static func load(_ defaults: UserDefaults) -> AuthoringOptions {
        guard let bytes = defaults.data(forKey: key), bytes.count <= 8192,
            let value = try? JSONDecoder().decode(AuthoringOptions.self, from: bytes), value.valid
        else { return AuthoringOptions() }
        return value
    }

    /// Invoked only for a blank document. Imports, examples and reopened maps
    /// always retain their own drawing and layout settings.
    nonisolated static func newMap(_ defaults: UserDefaults = DesignStore.domain) -> MapFile {
        var file = DesignStore.newMap(defaults)
        let options = load(defaults)
        file.map.arrangement.automatic = options.automatic
        file.map.arrangement.grid = options.grid
        file.map.arrangement.snap = options.snap
        return file
    }
    func reset() {
        value = AuthoringOptions()
        smoothEdges = true
        translucentLabels = true
        defaults.removeObject(forKey: Self.smoothKey)
        defaults.removeObject(forKey: Self.platesKey)
        defaults.removeObject(forKey: Self.key)
        folder.clear()
    }
    var spellingLanguage: String? {
        let value = value.language
        return !value.isEmpty && NSSpellChecker.shared.availableLanguages.contains(value) ? value : nil
    }
}

/// A location hint for native panels. Opening a panel never grants the map
/// access to its directory or makes the bookmark part of a saved file.
@Observable final class StartFolder {
    static let key = "PanelFolderBookmark"
    private let defaults: UserDefaults
    private var revision = 0
    init(_ defaults: UserDefaults) { self.defaults = defaults }
    var needsAccess: Bool {
        defaults.object(forKey: Self.key) != nil && url == nil
    }
    var url: URL? {
        _ = revision
        guard let bytes = defaults.data(forKey: Self.key), bytes.count <= 1024 * 1024 else { return nil }
        do {
            var stale = false
            let folder = try URL(
                resolvingBookmarkData: bytes, options: [.withSecurityScope, .withoutUI, .withoutMounting],
                relativeTo: nil, bookmarkDataIsStale: &stale)
            guard folder.isFileURL else { return nil }
            return try LocalFiles.access(folder) {
                var fresh = folder
                fresh.removeAllCachedResourceValues()
                guard try fresh.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else { return nil }
                if stale {
                    let replacement = try folder.bookmarkData(
                        options: .withSecurityScope,
                        includingResourceValuesForKeys: nil, relativeTo: nil)
                    defaults.set(replacement, forKey: Self.key)
                }
                return folder
            }
        } catch { return nil }
    }
    func choose(_ folder: URL) throws {
        guard folder.isFileURL else { throw LocalIssue.reconnect }
        try LocalFiles.access(folder) {
            var fresh = folder
            fresh.removeAllCachedResourceValues()
            guard try fresh.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else {
                throw LocalIssue.reconnect
            }
            let bytes = try folder.bookmarkData(
                options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
            guard bytes.count <= 1024 * 1024 else { throw LocalIssue.reconnect }
            defaults.set(bytes, forKey: Self.key)
            revision += 1
        }
    }
    func clear() {
        defaults.removeObject(forKey: Self.key)
        revision += 1
    }

    func apply(_ panel: NSSavePanel) {
        if let url { LocalFiles.access(url) { panel.directoryURL = url } }
    }
}
