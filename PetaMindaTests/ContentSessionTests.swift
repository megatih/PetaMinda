import AppKit
import Foundation
import MindaCore
import MindaFiles
import Testing
@testable import PetaMinda

@MainActor
struct ContentSessionTests {
    func session() throws -> EditorSession {
        var map = MindMap(title: "Field book", id: "r")
        let a = try map.add(to: "r", title: "Field")
        _ = try map.add(to: a, title: "Lab")
        return EditorSession(document: MapDocument(MapFile(map: map)))
    }

    @Test func noteFormattingAndHistory() throws {
        let editor = try session()
        let undo = UndoManager()
        editor.undo = undo
        var style = IdeaStyle()
        style.fontFamily = "Helvetica"
        style.fontSize = 18
        style.text = "#1255AE"
        style.bold = true
        style.italic = true
        style.underline = true
        var span = NoteSpan("A noisy park 🌳\n", style: style)
        span.background = "#FFF7AE"
        span.alignment = "center"
        span.strike = true
        span.link = "https://example.org/parks"
        let note = MapNote([span, NoteSpan("鳥の声")])
        let rendered = NoteText.attributed(note)
        let value = NoteText.read(rendered)
        #expect(value.text == note.text)
        let first = try #require(value.spans.first)
        #expect(first.label.bold && first.label.italic && first.label.underline && first.strike)
        #expect(first.link == span.link)
        #expect(first.label.color == span.label.color)
        #expect(first.background == span.background)
        #expect(first.alignment == span.alignment)
        let exported = try NoteText.rtf(value)
        let output = try NSAttributedString(
            data: exported, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
        #expect(output.string == note.text)
        editor.showContent(.notes)
        #expect(editor.contentTool == .notes)
        editor.contentTool = nil
        #expect(editor.document.revision == 0)
        editor.writeNote(value, to: "r")
        #expect(editor.current?.content.note == value)
        undo.undo()
        editor.synchronize()
        #expect(editor.current?.content.note == nil)
        undo.redo()
        editor.synchronize()
        #expect(editor.current?.content.note == value)
        editor.writeNote(MapNote(""), to: "r")
        #expect(editor.current?.content.note == nil)
    }

    @Test func commentsFollowOutline() throws {
        let editor = try session()
        let ids = editor.document.file.map.ideas.map(\.id)
        editor.addComment("", author: "")
        #expect(editor.document.revision == 0)
        editor.addComment("Early review", author: "First")
        editor.select(ids[2])
        editor.addComment("Late review", author: "Second")
        editor.select(ids[1])
        editor.fold()
        editor.findComment(backward: false)
        #expect(editor.primary == ids[2])
        #expect(editor.current?.content.comments.first?.author == "Second")
        editor.findComment(backward: false)
        #expect(editor.primary == "r")
        editor.findComment(backward: true)
        #expect(editor.primary == ids[2])
        editor.deleteComment(try #require(editor.current?.content.comments.first?.id))
        #expect(editor.current?.content.comments.isEmpty == true)
        editor.clearComments()
        #expect(!editor.hasComments)
    }

    @Test func linkPermissionsStayOnMac() throws {
        let id = UUID()
        let folder = FileManager.default.temporaryDirectory.appending(path: id.uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "Lesson.txt")
        let store = LocalBookmarks(folder: folder.appending(path: "Bookmarks"))
        let data = Data("Draft".utf8)
        try data.write(to: url)
        #expect(try LocalFiles.bytes(at: url, limit: 20) == data)
        #expect(throws: MapError.limitExceeded) { try LocalFiles.bytes(at: url, limit: 2) }
        #expect(throws: MapError.invalidFile) { try LocalFiles.bytes(at: folder) }
        #expect(throws: LocalIssue.reconnect) { try store.resolve(id) }
        try store.remember(url, as: id)
        let target = try store.resolve(id)
        #expect(target.lastPathComponent == "Lesson.txt")
        let editor = try session()
        var link = MapLink(name: "Lesson.txt", kind: .file, localID: id)
        editor.saveLink(link, to: "r")
        link.name = "Lesson plan"
        editor.saveLink(link, to: "r")
        #expect(editor.current?.content.links == [link])
        let graph = try JSONEncoder().encode(editor.document.file.map)
        #expect(!String(decoding: graph, as: UTF8.self).contains(folder.path))
        editor.embed(data, name: "Summary.txt", to: "r")
        let attachment = try #require(editor.current?.content.links.last)
        let key = try #require(attachment.resourceKey)
        let package = try MapDocument.package(editor.document.file)
        #expect(try NativePackage.decode(package).resources[key] == data)
        editor.deleteLink(attachment.id)
        editor.deleteLink(link.id)
        #expect(editor.current?.content.links.isEmpty == true)
        #expect(editor.document.file.resources.isEmpty)
        store.forget(id)
        #expect(throws: LocalIssue.reconnect) { try store.resolve(id) }
    }
}
