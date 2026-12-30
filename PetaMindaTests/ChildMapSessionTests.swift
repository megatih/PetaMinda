import Foundation
import MindaCore
import MindaFiles
import Testing
@testable import PetaMinda

@MainActor struct ChildMapSessionTests {
    @Test func newPackageAndLinks() async throws {
        let tmp = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let urls = ["Parent", "Child", "Stale"].map {
            tmp.appending(path: $0 + ".petaminda", directoryHint: .isDirectory)
        }
        let bookmarks = LocalBookmarks(folder: tmp.appending(path: "grants"))
        let editor = EditorSession(document: MapDocument())
        editor.insert()
        editor.commit("Observations")
        let branch = try #require(editor.primary)
        editor.insert()
        editor.commit("Details")
        editor.select(branch)
        let before = editor.document.file
        try NativePackage.write(before, to: urls[0])
        let revision = editor.document.revision
        await editor.moveToChild { _ in urls[1] }
        #expect(editor.issue == ChildMapError.saveFirst.localizedDescription)
        editor.sourceURL = urls[0]
        editor.issue = nil
        await editor.moveToChild(bookmarks: bookmarks) { _ in nil }
        #expect(editor.issue == nil && editor.document.revision == revision)
        await editor.moveToChild(bookmarks: bookmarks) { _ in urls[0] }
        #expect(editor.issue == LocalIssue.overwrite.localizedDescription)
        #expect(try NativePackage.open(urls[0]) == before)
        editor.issue = nil
        await editor.moveToChild(bookmarks: bookmarks, write: { _, _ in throw LocalIssue.unavailable }) { _ in
            urls[1]
        }
        #expect(editor.issue == LocalIssue.unavailable.localizedDescription && editor.document.file == before)
        #expect(!FileManager.default.fileExists(atPath: urls[1].path))
        editor.issue = nil
        await editor.moveToChild(bookmarks: bookmarks) { _ in
            editor.edit("External change") { try $0.map.modify(branch) { $0.title = "Draft" } }
            return urls[2]
        }
        #expect(
            editor.issue == LocalIssue.stale.localizedDescription
                && !FileManager.default.fileExists(atPath: urls[2].path))
        editor.issue = nil
        let undo = UndoManager()
        undo.groupsByEvent = false
        editor.undo = undo
        undo.beginUndoGrouping()
        await editor.moveToChild(bookmarks: bookmarks) { _ in urls[1] }
        undo.endUndoGrouping()
        try #require(editor.issue == nil)
        #expect(editor.document.file.map.ideas.count == 2)
        let saved = try NativePackage.open(urls[1])
        #expect(saved.map.title == "Draft")
        let to = try #require(editor.current?.content.links.first?.localID)
        let from = try #require(saved.map.idea(branch)?.content.links.first?.localID)
        #expect(try bookmarks.resolve(to).lastPathComponent == "Child.petaminda")
        #expect(try bookmarks.resolve(from).lastPathComponent == "Parent.petaminda")
        undo.undo()
        editor.synchronize()
        #expect(editor.document.file.map.ideas.count == 3)
        await editor.moveToChild(bookmarks: bookmarks) { _ in urls[1] }
        #expect(editor.issue == LocalIssue.overwrite.localizedDescription)
        #expect(try NativePackage.open(urls[1]) == saved)
        #expect(editor.document.file.map.ideas.count == 3)
        editor.issue = nil
        editor.undo = nil
        await editor.moveToChild(
            bookmarks: bookmarks,
            write: { value, url in
                try await LocalFiles.writeNewMap(value, to: url)
                editor.edit("External change") { try $0.map.modify(branch) { $0.title = "Latest" } }
            }
        ) { _ in urls[2] }
        #expect(editor.issue == LocalIssue.stale.localizedDescription)
        #expect(editor.document.file.map.ideas.count == 3 && editor.current?.title == "Latest")
        #expect(try NativePackage.open(urls[2]).map.title == "Draft")
    }
}
