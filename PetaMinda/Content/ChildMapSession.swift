import Foundation
import MindaCore
import MindaFiles
import UniformTypeIdentifiers

extension EditorSession {
    var canCreateChild: Bool {
        guard ready, selection.count == 1, let idea = current, idea.parent != nil else { return false }
        return document.file.map.ideas.contains { $0.parent == idea.id }
    }

    func chooseChildMap() async {
        await moveToChild { title in
            let safe = MapLink.safe(title) && title.utf8.count <= 192 ? title : "Child Map"
            return await LocalFiles.destination(name: safe + ".petaminda", types: [.petaMinda])
        }
    }

    func moveToChild(
        bookmarks: LocalBookmarks = .shared, write: (MapFile, URL) async throws -> Void = LocalFiles.writeNewMap,
        destination: (String) async -> URL?
    ) async {
        guard canCreateChild, let current else { issue = ChildMapError.chooseBranch.localizedDescription; return }
        guard let parent = sourceURL, parent.isFileURL, FileManager.default.fileExists(atPath: parent.path) else {
            issue = ChildMapError.saveFirst.localizedDescription
            return
        }
        let revision = document.revision
        guard let child = await destination(current.title) else { return }
        let location = child.resolvingSymlinksInPath().standardizedFileURL
        let original = parent.resolvingSymlinksInPath().standardizedFileURL
        func checkRevision() throws {
            guard revision == document.revision, sourceURL == parent, draft == nil else { throw LocalIssue.stale }
        }
        do {
            try Task.checkCancellation()
            try checkRevision()
            guard child.isFileURL, child.pathExtension.lowercased() == MindaFormat.fileExtension,
                !location.pathComponents.starts(with: original.pathComponents),
                !FileManager.default.fileExists(atPath: child.path)
            else { throw LocalIssue.overwrite }
            let parts = try ChildMap(
                document.file, at: current.id, parentName: parent.lastPathComponent,
                childName: child.lastPathComponent)
            try bookmarks.remember(parent, as: parts.parentID)
            do {
                if let key = document.key {
                    try await LocalFiles.writeNewMap(parts.child, to: child, key: key)
                } else {
                    try await write(parts.child, child)
                }
            } catch { bookmarks.forget(parts.parentID); throw error }
            // Keep the saved copy even if the original changed during the write.
            try Task.checkCancellation()
            try checkRevision()
            try bookmarks.remember(child, as: parts.childID)
            if edit("Move to Child Map", { $0 = parts.parent }) {
                select(current.id, reveal: true)
            } else {
                bookmarks.forget(parts.childID)
            }
        } catch is CancellationError {} catch { issue = error.localizedDescription }
    }
}

extension LocalFiles {
    @concurrent static func writeNewMap(_ file: MapFile, to url: URL) async throws {
        try await writeNewMap(file, to: url, key: nil)
    }

    @concurrent static func writeNewMap(_ file: MapFile, to url: URL, key: DocumentKey?) async throws {
        try Task.checkCancellation()
        try access(url) {
            let manager = FileManager.default
            let stage = try manager.url(
                for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: url, create: true)
            defer { try? manager.removeItem(at: stage) }
            let temp = stage.appending(path: "Map.petaminda", directoryHint: .isDirectory)
            let wrapper = try key.map { try ProtectedMap(file, key: $0).package() } ?? MapDocument.package(file)
            try wrapper.write(to: temp, options: [], originalContentsURL: nil)
            if let key {
                guard let saved = try ProtectedMap.native(in: FileWrapper(url: temp)),
                    try saved.read(key: key) == file
                else { throw MapError.invalidFile }
            } else {
                guard try NativePackage.open(temp) == file else { throw MapError.invalidFile }
            }
            try Task.checkCancellation()
            // A move refuses an existing destination, including one created
            // while we were building and checking the package.
            try manager.moveItem(at: temp, to: url)
        }
    }
}
