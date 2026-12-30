import Foundation
import MindaCore
import Observation

extension LocalFiles {
    static func canPreview(_ name: String) -> Bool {
        guard MapLink.safe(name) else { return false }
        let ext = (name as NSString).pathExtension.lowercased()
        return [
            "txt", "rtf", "csv", "tsv", "pdf", "png", "gif", "jpg", "jpeg", "tif", "tiff", "heic", "heif",
            "webp", "caf", "m4a", "wav", "aif", "aiff", "mp3", "mp4", "m4v", "mov",
        ].contains(ext)
    }
}

extension MapLink {
    var offersLocalPreview: Bool {
        (kind == .file || kind == .attachment || kind == .audio) && LocalFiles.canPreview(name)
    }

    func editingAddress(_ raw: String, name: String, kind: Kind) -> Self {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var updated = MapLink(name: label.isEmpty ? value : label, kind: kind, address: value)
        updated.id = id
        if value == address && kind == self.kind {
            updated.preview = preview
            updated.fullScreen = fullScreen
            updated.autoplay = autoplay
        }
        return updated
    }
}

/// A preview owns either a private copy or a scoped bookmark, never both.
/// Preparing the copy may outlive the sheet or the slide that requested it.
@MainActor @Observable final class AttachmentPreview {
    private var item: URL?
    @ObservationIgnored private var request = UUID()
    @ObservationIgnored private var access: URL?
    @ObservationIgnored private var temporary: URL?
    var url: URL? {
        get { item }
        set { if newValue == nil { dismiss() } }
    }

    func present(
        _ link: MapLink, in file: MapFile, bookmarks: LocalBookmarks = .shared,
        write: @MainActor (Data, URL) async throws -> Void = { try await LocalFiles.write($0, to: $1) }
    ) async throws {
        dismiss()
        let token = request
        try Task.checkCancellation()
        guard link.offersLocalPreview else { throw LocalIssue.invalidMedia }
        if link.kind == .file {
            guard let id = link.localID else { throw LocalIssue.reconnect }
            let resolved = try bookmarks.resolve(id)
            let scoped = resolved.startAccessingSecurityScopedResource()
            do {
                guard FileManager.default.isReadableFile(atPath: resolved.path) else { throw LocalIssue.reconnect }
                let attributes = try resolved.resourceValues(forKeys: [
                    .isRegularFileKey, .isSymbolicLinkKey, .isAliasFileKey,
                ])
                guard attributes.isRegularFile == true, attributes.isSymbolicLink != true,
                    attributes.isAliasFile != true, LocalFiles.canPreview(resolved.lastPathComponent)
                else { throw LocalIssue.invalidMedia }
            } catch {
                if scoped { resolved.stopAccessingSecurityScopedResource() }
                throw error
            }
            if scoped { access = resolved }
            item = resolved
            return
        }
        guard let key = link.resourceKey, let bytes = file.resources[key] else { throw MapError.missingResource }
        guard bytes.count <= MapFile.attachmentLimit else { throw MapError.limitExceeded }
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700])
        let copy = folder.appending(path: link.name, directoryHint: .notDirectory)
        do {
            try await write(bytes, copy)
            try Task.checkCancellation()
            guard request == token else { throw CancellationError() }
            temporary = folder
            item = copy
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    func dismiss() {
        request = UUID()
        item = nil
        access?.stopAccessingSecurityScopedResource()
        access = nil
        if let temporary {
            try? FileManager.default.removeItem(at: temporary)
            self.temporary = nil
        }
    }

    isolated deinit { dismiss() }
}
