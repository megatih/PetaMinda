import AppKit
import Foundation
import MindaCore
import MindaFiles
import Testing
import UniformTypeIdentifiers
@testable import PetaMinda

@MainActor struct SecureDocumentTests {
    let phrase = "a walk on the coast"
    let next = "another day by the water"
    @Test func lockAndSave() async throws {
        let document = MapDocument()
        let history = UndoManager()
        history.groupsByEvent = false
        var dirtied = 0
        try await document.changeProtection(new: phrase, confirmation: phrase, revision: 0) { dirtied += 1 }
        #expect(document.hasPassword && !document.isLocked && dirtied == 1)
        history.beginUndoGrouping()
        try document.edit("Name", undo: history) { $0.map.ideas[0].title = "Quiet study" }
        history.endUndoGrouping()
        let file = document.file
        let image = try await document.snapshot(contentType: .petaMinda)
        let bytes = try #require(try ProtectedMap.native(in: image.wrapper())?.bytes)
        #expect(bytes.range(of: Data("Quiet study".utf8)) == nil)
        history.undo()
        #expect(document.hasPassword && document.file != file)
        history.redo()
        try await document.lock(undo: history)
        #expect(document.isLocked && document.key == nil && document.file != file && !history.canUndo)
        #expect(throws: ProtectionError.locked) { try document.edit("No", undo: nil) { _ in } }
        let closed = try await document.snapshot(contentType: .petaMinda)
        let reopened = MapDocument()
        try await reopened.apply(snapshot: try MapSnapshot.read(closed.wrapper()), previous: nil)
        #expect(reopened.isLocked && reopened.file != file)
        let before = reopened.revision
        await #expect(throws: ProtectionError.credentials) { try await reopened.unlock("not the phrase") }
        #expect(reopened.isLocked && before == reopened.revision)
        let untouched = try await reopened.snapshot(contentType: .petaMinda)
        #expect(
            try ProtectedMap.native(in: untouched.wrapper())?.bytes
                == ProtectedMap.native(in: closed.wrapper())?.bytes)
        try await reopened.unlock(phrase)
        #expect(reopened.file == file && reopened.hasPassword && !reopened.isLocked)
        try reopened.edit("Change", undo: nil) { $0.map.ideas[0].title = "Urban study" }
        let updated = try await reopened.snapshot(contentType: .petaMinda)
        let check = try #require(try ProtectedMap.native(in: updated.wrapper()))
        #expect(try check.unlock(password: phrase).file.map.title == "Urban study")
    }

    @Test func changeAndRemove() async throws {
        let doc = MapDocument()
        var count = 0
        try await doc.changeProtection(new: phrase, confirmation: phrase, revision: 0) { count += 1 }
        let r = doc.revision
        await #expect(throws: ProtectionError.confirmation) {
            try await doc.changeProtection(current: phrase, new: next, confirmation: phrase, revision: r) {
                count += 1
            }
        }
        await #expect(throws: ProtectionError.credentials) {
            try await doc.changeProtection(current: next, new: nil, revision: r) { count += 1 }
        }
        await #expect(throws: LocalIssue.stale) {
            try await doc.changeProtection(current: phrase, new: nil, revision: r - 1) { count += 1 }
        }
        #expect(doc.revision == r && count == 1)
        try await doc.changeProtection(current: phrase, new: next, confirmation: next, revision: r) { count += 1 }
        let updated = try await doc.snapshot(contentType: .petaMinda)
        let box = try #require(try ProtectedMap.native(in: updated.wrapper()))
        #expect(throws: ProtectionError.credentials) { try box.unlock(password: phrase) }
        #expect(try box.unlock(password: next).file == doc.file)
        try await doc.changeProtection(current: next, new: nil, revision: doc.revision) { count += 1 }
        #expect(!doc.hasPassword && count == 3)
        let plain = try await doc.snapshot(contentType: .petaMinda)
        #expect(try NativePackage.decode(plain.wrapper()) == doc.file)
    }

    @Test func travelAndChild() async throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString + ".petapack")
        let child = url.deletingPathExtension().appendingPathExtension("petaminda")
        defer {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: child)
        }
        let editor = EditorSession(document: MapDocument())
        var job = MapOutput(file: editor.document.file, revision: 0)
        job.kind = .petapack
        let ready = try await OutputWorker.prepare(job, file: editor.document.file)
        try await job.save(ready, to: url, editor: editor, password: phrase)
        let data = try Data(contentsOf: url)
        guard case .locked(let protected) = try ExchangeContent.read(data, type: .petaPack)
        else { Issue.record("Expected encrypted travel pack"); return }
        let copy = try protected.unlock(password: phrase)
        let newDoc = MapDocument(copy.file, importedFrom: url, key: copy.key)
        #expect(newDoc.hasPassword && newDoc.file == editor.document.file)
        try await LocalFiles.writeNewMap(newDoc.file, to: child, key: newDoc.key)
        let childBox = try #require(try ProtectedMap.native(in: FileWrapper(url: child)))
        #expect(try childBox.unlock(password: phrase).file == newDoc.file)
        #expect(throws: ProtectionError.locked) { try NativePackage.open(child) }
        job.kind = .imx
        let fresh = try await OutputWorker.prepare(job, file: editor.document.file)
        await #expect(throws: MapError.invalidFile) {
            try await job.save(fresh, to: url.appendingPathExtension("imx"), editor: editor, password: phrase)
        }
    }
}
