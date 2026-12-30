import Foundation
import MindaCore
import Testing
@testable import PetaMinda

@MainActor struct PreviewTests {
    @Test func embeddedAndLinked() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = LocalBookmarks(folder: folder.appending(path: "Access"))
        let bytes = Data("Revision 1".utf8)
        var file = MapFile(map: MindMap(title: "Script", id: "r"))
        try file.attach(bytes, name: "Draft.txt", to: "r")
        let link = try #require(file.map.idea("r")?.content.links.first)
        let preview = AttachmentPreview()
        try await preview.present(link, in: file)
        let copy = try #require(preview.url)
        #expect(try Data(contentsOf: copy) == bytes)
        let local = folder.appending(path: "Draft.txt")
        let id = UUID()
        let current = Data("Revision 2".utf8)
        try current.write(to: local)
        try store.remember(local, as: id)
        let reference = MapLink(name: "Draft.txt", kind: .file, localID: id)
        try await preview.present(reference, in: file, bookmarks: store)
        let original = try #require(preview.url)
        #expect(!FileManager.default.fileExists(atPath: copy.deletingLastPathComponent().path))
        #expect(try Data(contentsOf: original) == current)
        preview.url = nil
        #expect(try Data(contentsOf: local) == current)
        #expect(preview.url == nil)
        store.forget(id)
        await #expect(throws: LocalIssue.reconnect) {
            try await preview.present(reference, in: file, bookmarks: store)
        }
        try store.remember(folder, as: id)
        await #expect(throws: LocalIssue.invalidMedia) {
            try await preview.present(reference, in: file, bookmarks: store)
        }
        let wrong = folder.appending(path: "Draft.command")
        try current.write(to: wrong)
        try store.remember(wrong, as: id)
        await #expect(throws: LocalIssue.invalidMedia) {
            try await preview.present(reference, in: file, bookmarks: store)
        }
        #expect(preview.url == nil)
    }

    @Test func stalePreparationAndMissingData() async throws {
        let preview = AttachmentPreview()
        var file = MapFile(map: MindMap(title: "Offline", id: "r"))
        try file.attach(Data([10, 20]), name: "Cafe.txt", to: "r")
        let link = try #require(file.map.idea("r")?.content.links.first)
        var pending: URL?
        do {
            try await preview.present(link, in: file) { data, url in
                try data.write(to: url)
                pending = url
                preview.dismiss()
            }
            Issue.record("Presented a dismissed item")
        } catch is CancellationError {}
        let path = try #require(pending)
        #expect(preview.url == nil && !FileManager.default.fileExists(atPath: path.path))
        file.resources.removeAll()
        await #expect(throws: MapError.missingResource) { try await preview.present(link, in: file) }
        for name in ["notes/secret.txt", "../Summary.txt", "File.app", "Bill.pdf.command", "Visit.webloc"] {
            #expect(!LocalFiles.canPreview(name))
        }
        for name in ["Tutor.MP4", "Sea.MOV", "Slide.m4v", "Voice.MP3", "Summary.pdf"] {
            #expect(LocalFiles.canPreview(name))
        }
        var web = MapLink(name: "Video.mp4", kind: .web, address: "https://example.org/clip.mp4")
        web.autoplay = true
        web.fullScreen = true
        web.preview = true
        #expect(!web.offersLocalPreview)
        await #expect(throws: LocalIssue.invalidMedia) { try await preview.present(web, in: file) }
        #expect(preview.url == nil)
        let changed = web.editingAddress(web.address, name: "Speaker", kind: .web)
        #expect(changed.id == web.id && changed.preview == true && changed.fullScreen == true)
        let replaced = changed.editingAddress("me@example.org", name: "", kind: .email)
        #expect(replaced.autoplay == nil && replaced.name == "me@example.org")
        let broken = MapLink(name: "Unknown", kind: .unresolved, address: "old location")
        let fixed = broken.editingAddress("https://example.org", name: "", kind: .web)
        #expect(fixed.externalURL != nil && fixed.id == broken.id)
    }
}
