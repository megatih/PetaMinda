import AppKit
import MindaCore
import MindaFiles
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct ThemeLibraryTests {
    @Test func persist() throws {
        let key = "ThemeTests-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: key))
        defer { defaults.removePersistentDomain(forName: key) }
        let library = DesignStore(defaults)
        let older = DesignStore(defaults)
        let first = try #require(library.book.items().first)
        try library.favorite(first.id)
        #expect(throws: DesignIssue.stale) { try older.favorite(first.id) }
        #expect(older.book.favorites == [first.id])
        var draft = try #require(DesignCatalog.themes.last)
        draft.colors.central = "#C91F61"
        let item = try library.save(draft, name: "Creative Work")
        try library.favorite(item)
        try library.setDefault(item)
        try library.remember(item)
        let sample = DesignStore.newMap(defaults)
        #expect(sample.map.theme.name == "Creative Work")
        #expect(sample.map.ideas[0].style.fill == "#C91F61")
        let found = try #require(DesignStore(defaults).book.lookup(item))
        #expect(found.design.colors == draft.colors)
        #expect(DesignStore(defaults).book.last == item)
        #expect(throws: DesignIssue.duplicate) { try library.save(draft, name: "créative work") }
        #expect(throws: DesignIssue.builtin) { try library.remove(first.id) }
        #expect(throws: DesignIssue.builtin) { try library.save(draft, name: "Replace", replacing: first.id) }
        draft.colors.central = "#221133"
        let changed = try library.save(draft, name: "Creative Work", replacing: item)
        #expect(changed == item)
        #expect(DesignStore.newMap(defaults).map.ideas[0].style.fill == "#221133")
        #expect(sample.map.ideas[0].style.fill == "#C91F61")
        for part in DesignPart.allCases {
            let token = try library.save(draft, part: part, name: "My choice")
            let saved = try #require(library.book.lookup(token))
            #expect(saved.part == part && saved.design.componentName(part) == "My choice")
            #expect(library.book.items(part).contains(where: { $0.id == token }))
            #expect(throws: DesignIssue.missing) { try library.setDefault(token) }
            try library.remove(token)
            #expect(library.book.lookup(token) == nil)
        }
        try library.remove(item)
        #expect(library.book.last == nil && library.book.initial == nil && !library.book.favorites.contains(item))
        #expect(DesignStore.newMap(defaults).map.theme == MapTheme())
        try library.reset()
        #expect(DesignStore(defaults).book.favorites.isEmpty)
    }

    @Test func reject() throws {
        let key = "ThemeTests-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: key))
        defer { defaults.removePersistentDomain(forName: key) }
        defaults.set(Data("broken".utf8), forKey: DesignStore.key)
        let store = DesignStore(defaults)
        #expect(store.unreadable)
        #expect(throws: DesignIssue.damaged) { try store.save(MapDesign(), name: "New") }
        #expect(DesignStore.newMap(defaults).map.theme == MapTheme())
        try store.reset()
        #expect(!store.unreadable)
        #expect(throws: DesignIssue.name) { try store.save(MapDesign(), name: "\n ") }
        #expect(throws: DesignIssue.missing) { try store.favorite("invalid") }
        var invalid = MapDesign()
        invalid.type.titleSize = 0
        #expect(throws: DesignIssue.damaged) { try store.save(invalid, name: "New") }
        defaults.set(Data(repeating: 0, count: DesignStore.limit + 1), forKey: DesignStore.key)
        #expect(DesignStore(defaults).unreadable)
    }

    @Test func previewTransaction() async throws {
        let file = try Starter.rail()
        let editor = EditorSession(document: MapDocument(file))
        let manager = UndoManager()
        manager.groupsByEvent = false
        editor.undo = manager
        editor.select(file.map.ideas[1].id)
        let session = DesignSession(editor)
        var values = session.initial
        values.design = try #require(DesignCatalog.themes.last)
        values.parts = DesignPart.all
        let full = try await session.preview(values)
        #expect(full.image.width > 0)
        #expect(file == editor.document.file && full.file != file)
        values.scope = .trees
        values.parts = [.type, .colors]
        let partial = try await session.preview(values)
        #expect(partial.file.map.ideas[0] == file.map.ideas[0])
        #expect(partial.file.map.ideas[1] != file.map.ideas[1])
        #expect(partial.file.map.ideas[2] != file.map.ideas[2])
        #expect(partial.file.map.ideas[5] == file.map.ideas[5])
        manager.beginUndoGrouping()
        try session.apply(partial, to: editor)
        manager.endUndoGrouping()
        #expect(editor.document.file == partial.file)
        #expect(throws: LocalIssue.stale) { try session.apply(full, to: editor) }
        manager.undo()
        #expect(editor.document.file == file)
        manager.redo()
        #expect(editor.document.file == partial.file)
    }
}
