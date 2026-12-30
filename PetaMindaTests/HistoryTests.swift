import AppKit
import Foundation
import MindaCore
import MindaFiles
import Testing
@testable import PetaMinda

@MainActor private final class MockHistory: RecentSource {
    var urls: [URL] = []
    var writes = 0
    func clear() { urls = []; writes += 1 }
    func note(_ url: URL) { urls.removeAll { $0 == url }; urls.insert(url, at: 0); writes += 1 }
}

@MainActor struct HistoryTests {
    @Test func recentOrderAndStaleRemoval() throws {
        let fake = MockHistory()
        let files = (0...4).map { URL.temporaryDirectory.appending(path: "Example-\($0).petaminda") }
        fake.urls = files
        let history = RecentHistory(source: fake)
        #expect(history.files == files)
        try history.remove(files[2])
        #expect(history.files == [files[0], files[1], files[3], files[4]])
        let before = fake.writes
        fake.urls.insert(files[2], at: 0)
        #expect(throws: HistoryIssue.changed) { try history.clear() }
        #expect(fake.writes == before && history.files == fake.urls)
        try history.clear()
        #expect(history.files.isEmpty && fake.urls.isEmpty)
        #expect(throws: HistoryIssue.changed) { try history.remove(files[0]) }
    }

    @Test func previousRevision() async throws {
        let manager = FileManager.default
        let base = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try manager.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: base) }
        let target = base.appending(path: "Notebook.petaminda", directoryHint: .isDirectory)
        let earlier = base.appending(path: "Snapshot.petaminda", directoryHint: .isDirectory)
        let old = try Starter.rail()
        var new = old
        new.map.ideas[0].title = "Revised title"
        try NativePackage.write(old, to: earlier)
        try NativePackage.write(new, to: target)
        let created = try NSFileVersion.addOfItem(at: target, withContentsOf: earlier, options: [])
        defer { try? created.remove() }
        let versions = try await DiskRevision.list(target)
        let revision = try #require(versions.first { !$0.current })
        let previous = try await revision.copy()
        #expect(previous.file.map.ideas == old.map.ideas)
        #expect(previous.file.map.id != old.map.id)
        #expect(try NativePackage.open(target) == new)
    }

    @Test func localVersions() async throws {
        let base = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) }
        let target = base.appending(path: "Forest.petaminda", directoryHint: .isDirectory)
        let file = try Starter.rail()
        try NativePackage.write(file, to: target)
        let available = try await DiskRevision.list(target)
        #expect(available.first?.current == true)
        let current = try #require(available.first)
        let doc = try await current.copy()
        #expect(!doc.isLocked && doc.file.map.ideas == file.map.ideas && doc.file.map.id != file.map.id)
        try doc.edit("Change", undo: nil) { $0.map.ideas[0].title = "Changing" }
        #expect(try NativePackage.open(target) == file)
        let locked = base.appending(path: "Secure.petaminda", directoryHint: .isDirectory)
        let passphrase = "vault test copy"
        let key = try DocumentKey(password: passphrase)
        try ProtectedMap(file, key: key).package().write(to: locked, options: .atomic, originalContentsURL: nil)
        let lockedFiles = try await DiskRevision.list(locked)
        let item = try #require(lockedFiles.first)
        let copy = try await item.copy()
        #expect(copy.isLocked && copy.file.map.title != file.map.title)
        try await copy.unlock(passphrase)
        #expect(copy.hasPassword && copy.file.map.ideas == file.map.ideas)
        #expect(copy.file.map.id != file.map.id)
        let openedID = copy.file.map.id
        try await copy.lock(undo: nil)
        try await copy.unlock(passphrase)
        #expect(copy.file.map.id == openedID)
        try FileManager.default.removeItem(at: target)
        await #expect(throws: (any Error).self) { try await current.copy() }
        await #expect(throws: (any Error).self) { try await DiskRevision.list(target) }
        try Data("Not a package".utf8).write(to: target)
        await #expect(throws: (any Error).self) { try await DiskRevision.list(target) }
    }
}
