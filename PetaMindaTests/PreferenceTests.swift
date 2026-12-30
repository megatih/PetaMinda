import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import SwiftUI
import Testing
@testable import PetaMinda

@MainActor struct PreferenceTests {
    @Test func persistenceAndWindowIsolation() throws {
        let name = "Preferences-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let model = Preferences(defaults)
        let old = EditorSession(document: MapDocument(), options: model.value)
        #expect(!old.inspector && !old.outlineVisible && old.showPins)
        model.value.launch = .blank
        model.value.showInspector = true
        model.value.showOutline = true
        model.value.showOverview = true
        model.value.showPins = false
        model.value.showGrid = true
        model.value.showControls = true
        model.value.showFolds = true
        model.value.automatic = true
        model.value.snap = true
        model.value.grid = 26
        model.value.author = "Li"
        #expect(Preferences(defaults).smoothEdges && Preferences(defaults).translucentLabels)
        model.smoothEdges = false
        model.translucentLabels = false
        let next = Preferences(defaults)
        #expect(!next.smoothEdges && !next.translucentLabels)
        #expect(next.value == model.value)
        let file = Preferences.newMap(defaults)
        #expect(file.map.arrangement.grid == 26 && file.map.arrangement.snap && file.map.arrangement.automatic)
        let new = EditorSession(document: MapDocument(file), options: next.value)
        #expect(new.inspector && new.outlineVisible && new.overview && new.showFolds && new.gridVisible)
        #expect(!new.showPins && !new.handles.isEmpty)
        #expect(!old.inspector && old.handles.isEmpty && !old.document.file.map.arrangement.automatic)
        let sample = try Starter.rail()
        let imported = EditorSession(document: MapDocument(sample), options: next.value)
        #expect(imported.document.file == sample)
        model.reset()
        #expect(Preferences(defaults).smoothEdges && Preferences(defaults).translucentLabels)
        #expect(Preferences(defaults).value == AuthoringOptions())
        #expect(new.inspector && new.overview)
        #expect(Preferences.newMap(defaults).map.arrangement == MapArrangement())
    }

    @Test func malformedAndFolder() throws {
        let name = "Options-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(Data([1, 2, 3]), forKey: Preferences.key)
        let preferences = Preferences(defaults)
        #expect(preferences.value == AuthoringOptions())
        var draft = preferences.value
        draft.grid = 10001
        draft.author = String(repeating: "a", count: 210)
        defaults.set(try JSONEncoder().encode(draft), forKey: Preferences.key)
        #expect(Preferences(defaults).value == AuthoringOptions())
        let base = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) }
        try preferences.folder.choose(base)
        #expect(preferences.folder.url?.resolvingSymlinksInPath().path == base.resolvingSymlinksInPath().path)
        let file = base.appending(path: "file.txt")
        try Data().write(to: file)
        #expect(throws: LocalIssue.reconnect) { try preferences.folder.choose(file) }
        defaults.set(Data([1, 2, 3]), forKey: StartFolder.key)
        #expect(preferences.folder.url == nil && preferences.folder.needsAccess)
        preferences.reset()
        #expect(preferences.folder.url == nil && !preferences.folder.needsAccess)
    }

    @Test func dropAndRecord() throws {
        var options = AuthoringOptions()
        options.imageAsIdea = true
        options.centerSelection = true
        let doc = MapDocument(try Starter.rail())
        let editor = EditorSession(document: doc, options: options)
        editor.resize(CGSize(width: 1140, height: 820))
        let id = doc.file.map.ideas[1].id
        editor.select(id, reveal: true)
        let scene = try #require(editor.scene)
        let region = try #require(scene.regions[id])
        #expect(abs(editor.camera.view(region).midX - 570) < 1)
        let initial = doc.file.map.ideas.count
        let data = try MapImage.encode(#require(MapMarker.star.image(side: 144)))
        let point = CGPoint(x: 482, y: 361)
        try editor.dropImage(data, at: point, target: nil)
        #expect(doc.file.map.ideas.count == initial + 1)
        #expect(
            editor.current?.kind == .central && editor.current?.imageKey != nil
                && editor.current?.position == point)
        try editor.dropImage(data, at: point, target: id)
        #expect(doc.file.map.ideas.count == initial + 1 && doc.file.map.pictures.first?.owner == id)
        editor.select(id)
        editor.showContent(.audio)
        #expect(!editor.takeRecordRequest(for: id))
        editor.contentTool = nil
        editor.recordNote()
        #expect(editor.takeRecordRequest(for: id))
        #expect(!editor.takeRecordRequest(for: id))
        editor.contentTool = nil
        editor.recordNote()
        editor.select(doc.file.map.ideas[0].id)
        #expect(!editor.takeRecordRequest(for: id))
    }
}
