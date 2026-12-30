import AppKit
import Foundation
import MindaCore
import UniformTypeIdentifiers

enum LocalIssue: LocalizedError, Equatable {
    case reconnect, invalidMedia, noPermission, unavailable, stale, overwrite
    var errorDescription: String? {
        switch self {
        case .reconnect: "This Mac can’t access the linked file. Choose Reconnect to locate it."
        case .invalidMedia: "This file can’t be read as the selected media type."
        case .noPermission:
            "Microphone access is off. You can allow it in System Settings under Privacy & Security, or import an audio file."
        case .unavailable: "No audio input is available. Check the selected device or import an audio file."
        case .stale: "The idea changed in another window. Reopen it and try again."
        case .overwrite: "Choose a new filename so the original document stays intact."
        }
    }
}

struct LocalBookmarks {
    let folder: URL
    static var shared: Self {
        #if DEBUG
            if let raw = UserDefaults.standard.string(forKey: "PetaMindaTemporaryLibrary"),
                let id = UUID(uuidString: raw)
            {
                return Self(
                    folder: URL.temporaryDirectory.appending(
                        path: "PreviewTests-" + id.uuidString, directoryHint: .isDirectory))
            }
        #endif
        return Self(
            folder: URL.applicationSupportDirectory.appending(
                path: "PetaMinda/File Access", directoryHint: .isDirectory))
    }
    func remember(_ url: URL, as id: UUID) throws {
        guard url.isFileURL else { throw LocalIssue.reconnect }
        try LocalFiles.access(url) {
            let data = try url.bookmarkData(
                options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: folder.appending(path: id.uuidString), options: .atomic)
        }
    }
    func resolve(_ id: UUID) throws -> URL {
        do {
            let data = try Data(contentsOf: folder.appending(path: id.uuidString))
            var stale = false
            let url = try URL(
                resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI, .withoutMounting],
                relativeTo: nil, bookmarkDataIsStale: &stale)
            guard url.isFileURL else { throw LocalIssue.reconnect }
            if stale { try remember(url, as: id) }
            return url
        } catch { throw LocalIssue.reconnect }
    }
    func forget(_ id: UUID) {
        try? FileManager.default.removeItem(at: folder.appending(path: id.uuidString))
    }
}

enum LocalFiles {
    nonisolated static func access<T>(_ url: URL, _ use: () throws -> T) rethrows -> T {
        let grant = url.startAccessingSecurityScopedResource()
        defer { if grant { url.stopAccessingSecurityScopedResource() } }
        return try use()
    }

    nonisolated static func bytes(at url: URL, limit: Int = MapFile.attachmentLimit) throws -> Data {
        guard url.isFileURL, limit >= 0, limit <= 512 * 1024 * 1024 else { throw MapError.invalidFile }
        return try access(url) {
            let info = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
            guard info.isRegularFile == true, info.isSymbolicLink != true else { throw MapError.invalidFile }
            guard let size = info.fileSize, size <= limit else { throw MapError.limitExceeded }
            let stream = try FileHandle(forReadingFrom: url)
            defer { try? stream.close() }
            let data = try stream.read(upToCount: limit + 1) ?? Data()
            guard data.count <= limit else { throw MapError.limitExceeded }
            return data
        }
    }

    @concurrent static func read(_ url: URL, limit: Int = MapFile.attachmentLimit) async throws -> Data {
        try Task.checkCancellation()
        let data = try bytes(at: url, limit: limit)
        try Task.checkCancellation()
        return data
    }

    static func destination(name: String, types: [UTType] = [], message: String? = nil) async -> URL? {
        let panel = NSSavePanel()
        if let message { panel.message = message }
        panel.nameFieldStringValue = MapLink.safe(name) ? name : "Untitled"
        if !types.isEmpty { panel.allowedContentTypes = types }
        panel.canCreateDirectories = true
        guard await present(panel) == .OK else { return nil }
        return panel.url
    }

    static func choose(_ prompt: String, types: [UTType] = [], multiple: Bool = false) async -> [URL] {
        let panel = NSOpenPanel()
        panel.prompt = prompt
        panel.allowsMultipleSelection = multiple
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        if !types.isEmpty { panel.allowedContentTypes = types }
        guard await present(panel) == .OK else { return [] }
        return panel.urls
    }

    private static func present(_ panel: NSSavePanel) async -> NSApplication.ModalResponse {
        Preferences.shared.folder.apply(panel)
        if let window = NSApp.keyWindow { return await panel.beginSheetModal(for: window) }
        return await panel.begin()
    }

    static func save(_ data: Data, name: String, types: [UTType] = []) async throws {
        guard let url = await destination(name: name, types: types) else { return }
        try await write(data, to: url)
    }

    @concurrent static func write(_ data: Data, to url: URL) async throws {
        try Task.checkCancellation()
        try access(url) { try data.write(to: url, options: .atomic) }
    }
}
