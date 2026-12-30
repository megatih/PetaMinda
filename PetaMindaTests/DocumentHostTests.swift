#if !SWIFT_PACKAGE
    import AppKit
    import Foundation
    import MindaCore
    import MindaFiles
    import Testing
    import UniformTypeIdentifiers
    @testable import PetaMinda

    /// Open a disposable file through the real SwiftUI document host. Keep
    /// its window offscreen. No events are sent to other apps or to the desktop.
    @MainActor struct DocumentHostTests {
        private func surface(_ view: NSView) -> MapCanvas? {
            if let surface = view as? MapCanvas { return surface }
            for child in view.subviews {
                if let result = surface(child) { return result }
            }
            return nil
        }
        @Test func upgradeOnEdit() async throws {
            let target = URL.temporaryDirectory.appending(
                path: UUID().uuidString + ".petaminda", directoryHint: .isDirectory)
            defer { try? FileManager.default.removeItem(at: target) }
            var file = MapFile(map: MindMap(title: "New route"))
            file.map.ideas[0].content.note = MapNote("Keep the route markers.")
            try NativePackage.write(file, to: target)
            let manifest = target.appending(path: "Manifest.json")
            func readManifest() throws -> [String: Any] {
                try #require(JSONSerialization.jsonObject(with: Data(contentsOf: manifest)) as? [String: Any])
            }
            var earlier = try readManifest()
            earlier["version"] = 1
            let priorManifest = try JSONSerialization.data(withJSONObject: earlier)
            try priorManifest.write(to: manifest)
            let map = target.appending(path: "Map.json")
            let priorMap = try Data(contentsOf: map)
            let (host, already) = try await NSDocumentController.shared.openDocument(
                withContentsOf: target, display: false)
            try #require(!already)
            defer { host.close() }
            if host.windowControllers.isEmpty { host.makeWindowControllers() }
            let view = try #require(host.windowControllers.first?.window?.contentView)
            for _ in 0..<250 {
                view.layoutSubtreeIfNeeded()
                if let canvas = surface(view), canvas.editor.document.revision > 0 { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            let canvas = try #require(surface(view))
            let document = canvas.editor.document
            try #require(document.file == file)
            #expect(!host.isDocumentEdited)
            #expect(try Data(contentsOf: map) == priorMap)
            #expect(try Data(contentsOf: manifest) == priorManifest)
            try document.edit("Update destination", undo: host.undoManager) { $0.map.ideas[0].title = "Harbour" }
            try await host.save(to: target, ofType: UTType.petaMinda.identifier, for: .autosaveInPlaceOperation)
            #expect(try readManifest()["version"] as? Int == 2)
            file.map.ideas[0].title = "Harbour"
            #expect(try NativePackage.open(target) == file)
        }

        @Test func protectedAutosave() async throws {
            let target = URL.temporaryDirectory.appending(
                path: UUID().uuidString + ".petaminda", directoryHint: .isDirectory)
            defer { try? FileManager.default.removeItem(at: target) }
            let file = MapFile(map: MindMap(title: "Coastal geography"))
            try MapDocument.package(file).write(to: target, options: .atomic, originalContentsURL: nil)
            let controller = NSDocumentController.shared
            let (host, already) = try await controller.openDocument(withContentsOf: target, display: false)
            try #require(!already)
            defer { host.close() }
            if host.windowControllers.isEmpty { host.makeWindowControllers() }
            let window = try #require(host.windowControllers.first?.window)
            let content = try #require(window.contentView)
            for _ in 0..<250 {
                content.layoutSubtreeIfNeeded()
                if let ready = surface(content), ready.editor.document.revision > 0 { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            let canvas = try #require(surface(content))
            let editor = canvas.editor
            let document = editor.document
            #expect(document.file == file)
            #expect(controller.document(for: window) === host)
            let phrase = "coastal geography test"
            try await document.changeProtection(new: phrase, confirmation: phrase, revision: document.revision) {
                host.updateChangeCount(.changeDone)
            }
            #expect(host.isDocumentEdited || host.hasUnautosavedChanges)
            try await host.save(to: target, ofType: UTType.petaMinda.identifier, for: .saveOperation)
            #expect(try FileManager.default.contentsOfDirectory(atPath: target.path) == ["Protected.pmeta"])
            let sealed = try #require(try ProtectedMap.native(in: FileWrapper(url: target)))
            #expect(try sealed.unlock(password: phrase).file == file)
            try document.edit("Rename", undo: host.undoManager) { $0.map.ideas[0].title = "River survey" }
            try await host.save(to: target, ofType: UTType.petaMinda.identifier, for: .autosaveInPlaceOperation)
            let again = try #require(try ProtectedMap.native(in: FileWrapper(url: target)))
            #expect(try again.unlock(password: phrase).file.map.title == "River survey")
            try await document.lock(undo: host.undoManager)
            try await host.save(to: target, ofType: UTType.petaMinda.identifier, for: .saveOperation)
            let locked = try #require(try ProtectedMap.native(in: FileWrapper(url: target)))
            #expect(try locked.unlock(password: phrase).file.map.title == "River survey")
            for _ in 0..<50 {
                content.layoutSubtreeIfNeeded()
                if surface(content) == nil { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(surface(content) == nil)
            try await document.unlock(phrase)
            for _ in 0..<50 {
                content.layoutSubtreeIfNeeded()
                if surface(content) != nil { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            let restored = try #require(surface(content))
            #expect(restored.editor !== editor)
            #expect(restored.editor.document.file.map.title == "River survey")
            try await document.changeProtection(current: phrase, new: nil, revision: document.revision) {
                host.updateChangeCount(.changeDone)
            }
            try await host.save(to: target, ofType: UTType.petaMinda.identifier, for: .saveOperation)
            #expect(try NativePackage.open(target).map.title == "River survey")
            #expect(!FileManager.default.fileExists(atPath: target.appending(path: "Protected.pmeta").path))
        }
    }
#endif
