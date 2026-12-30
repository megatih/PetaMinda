import Foundation
import MindaCore
import MindaRender
import Testing
@testable import MindaFiles

struct LibraryTests {
    let base = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    func clean() { try? FileManager.default.removeItem(at: base) }
    func example() throws -> MapFile {
        var file = MapFile(map: MindMap(title: "Community lab", id: "root"))
        let id = try file.map.add(to: "root", title: "Locations")
        let child = try file.map.add(to: id, title: "Foreshore")
        let other = try file.map.add(to: "root", title: "Review")
        try file.map.connect(id, to: child)
        try file.map.connect(id, to: other)
        _ = try file.attach(Data("field notes".utf8), name: "Visit.txt", to: id)
        file.resources["data/old"] = Data([1, 2])
        file.map.ideas[0].content.links = [MapLink(name: "Hidden file", kind: .file, localID: UUID())]
        return file
    }
    @Test func detachedHeading() async throws {
        defer { clean() }
        let repo = MapLibrary(at: base)
        let file = try example()
        let id = file.map.ideas[1].id
        let item = try LibraryCapture(part: file, selection: [id])
        let saved = try await repo.add(item, label: LibraryLabel("Places"), revision: 0)
        let entry = try #require(saved.entries.first)
        let copy = try await repo.open(entry.id)
        let top = try #require(copy.file.map.ideas.first)
        #expect(top.id == id && top.kind == .central && top.size.width > 0)
        let scene = try MapScene(copy.file)
        let label = try #require(scene.labelBounds[id])
        let child = try #require(scene.labelBounds[file.map.ideas[2].id])
        #expect(!label.intersects(child))
        #expect(try copy.fragment().map.ideas.first?.kind == .branch)
        #expect(try copy.fragment(floating: true).map.ideas.first?.kind == .central)
        #expect(file.map.ideas[1].kind == .branch)
    }
    @Test func immutablePreview() async throws {
        defer { clean() }
        let repo = MapLibrary(at: base)
        let item = try LibraryCapture(template: example())
        let first = try await repo.add(item, label: LibraryLabel("Keep"), revision: 0)
        let saved = try #require(first.entries.first)
        let bytes = try #require(try await repo.preview(saved))
        #expect(MapImage.decode(bytes, longestSide: 240) != nil)
        var modified = saved
        modified.favorite = true
        await #expect(throws: LibraryError.stale) { try await repo.preview(modified) }
        let other = MapLibrary(at: base)
        let otherBytes = try await other.preview(saved)
        #expect(otherBytes == bytes)
        let trash = try await repo.update(.trash(saved.id, true), revision: first.revision)
        let trashed = try #require(trash.entries.first)
        _ = try await repo.update(.delete(saved.id), revision: trash.revision)
        await #expect(throws: LibraryError.missing) { try await repo.preview(trashed) }
        await #expect(throws: LibraryError.damaged) { try await other.preview(saved) }
    }
    @Test func catalog() async throws {
        defer { clean() }
        let repo = MapLibrary(at: base)
        let second = MapLibrary(at: base)
        let empty = try await repo.index()
        #expect(empty.entries.isEmpty && empty.folders.isEmpty)
        let group = UUID(), sub = UUID()
        let one = try await repo.update(.folder(group, "  Client work ", nil), revision: empty.revision)
        #expect(one.folders.first?.name == "Client work")
        await #expect(throws: LibraryError.stale) {
            try await second.update(.removeFolder(group), revision: empty.revision)
        }
        await #expect(throws: LibraryError.duplicate) {
            try await repo.update(.folder(UUID(), "Clíent Work", nil), revision: one.revision)
        }
        let two = try await repo.update(.folder(sub, "Field", group), revision: one.revision)
        await #expect(throws: LibraryError.folder) {
            try await repo.update(.folder(group, "Loop", sub), revision: two.revision)
        }
        let item = try LibraryCapture(template: example())
        let label = LibraryLabel(" A / B ", notes: "Meeting", folder: sub)
        let index = try await repo.add(item, label: label, revision: two.revision)
        let first = try #require(index.entries.first)
        #expect(first.name == "A / B" && first.kind == .template)
        #expect(index.path(sub) == "Client work / Field")
        #expect(index.results(.folder(group), query: "meeting").count == 1)
        let pin = try await second.update(.favorite(first.id, true), revision: index.revision)
        #expect(pin.results(.favorites, query: "").map(\.id) == [first.id])
        let clone = try await repo.update(.duplicate(first.id, "Duplicate"), revision: pin.revision)
        let other = try #require(clone.entries.first(where: { $0.id != first.id }))
        let updated = try await second.update(
            .label(other.id, LibraryLabel("Marine", notes: "水辺", folder: group)), revision: clone.revision)
        #expect(updated.results(.all, query: "水辺").map(\.name) == ["Marine"])
        let removed = try await repo.update(.removeFolder(group), revision: updated.revision)
        #expect(removed.path(sub) == "Field" && removed.entries.first(where: { $0.id == other.id })?.folder == nil)
        await #expect(throws: LibraryError.inUse) {
            try await repo.update(.delete(other.id), revision: removed.revision)
        }
        let trash = try await repo.update(.trash(first.id, true), revision: removed.revision)
        #expect(trash.results(.trash, query: "").map(\.id) == [first.id])
        let restored = try await repo.update(.trash(first.id, false), revision: trash.revision)
        #expect(restored.results(.kind(.template), query: "").count == 2)
        let bin = try await repo.update(.trash(other.id, true), revision: restored.revision)
        let last = try await repo.update(.delete(other.id), revision: bin.revision)
        #expect(try await MapLibrary(at: base).index() == last)
        let open = try await second.open(first.id)
        #expect(open.file.map.id != (try await second.open(first.id)).file.map.id)
        #expect(open.file.map.ideas[0].content.links.first?.kind == .unresolved)
        #expect(open.file.resources["data/old"] == nil && open.file.map.ideas.count == 4)
        #expect(try await repo.preview(first.id) != nil)
    }

    @Test func partAndImage() async throws {
        defer { clean() }
        let repo = MapLibrary(at: base)
        let file = try example()
        let part = try LibraryCapture(part: file, selection: [file.map.ideas[1].id])
        let items = try await repo.add(part, label: LibraryLabel("Routes"), revision: 0)
        let saved = try #require(items.entries.first)
        let open = try await repo.open(saved.id)
        #expect(open.file.map.ideas.count == 2 && open.file.map.connections.count == 1)
        #expect(open.file.resources.count == 1)
        let snippet = try open.fragment()
        var map = MapFile()
        let new = try map.paste(snippet, into: map.map.ideas[0].id)
        let twice = try map.paste(snippet, into: map.map.ideas[0].id)
        #expect(new != twice && map.map.ideas.count == 5 && map.map.connections.count == 2)
        let picture = try MapImage.encode(#require(MapMarker.star.image(side: 96)))
        let credit = ArtCredit(title: "Star", alternative: "A five-pointed star", notice: "Figure by Star")
        let capture = try LibraryCapture(image: picture, credit: credit)
        let assets = try await repo.add(capture, label: LibraryLabel("Star"), revision: items.revision)
        let image = try #require(assets.results(.kind(.image), query: "").first)
        let read = try await repo.open(image.id)
        #expect(try read.artwork() == picture)
        #expect(read.artworkCredit == credit)
        let portable = try TravelPack.read(TravelPack.write(read.file).data)
        #expect(portable.map.artworkCredits == read.file.map.artworkCredits)
        #expect(try IMXWriter.write(portable).notices.contains(.credits))
        #expect(throws: LibraryError.wrongKind) { try open.artwork() }
        #expect(throws: LibraryError.wrongKind) { try read.fragment() }
        #expect(throws: MapError.invalidFile) { try LibraryCapture(image: Data([1])) }
    }
}

extension LibraryTests {
    @Test func protectedCaptures() async throws {
        defer { clean() }
        let store = MapLibrary(at: base)
        let file = try example()
        let item = try LibraryCapture(template: file, key: DocumentKey(password: "synthetic case"))
        let index = try await store.add(item, label: LibraryLabel("Template 1"), revision: 0)
        let entry = try #require(index.entries.first)
        #expect(entry.locked && entry.kind == .template)
        #expect(try await store.preview(entry.id) == nil)
        await #expect(throws: ProtectionError.locked) { try await store.open(entry.id) }
        await #expect(throws: ProtectionError.credentials) { try await store.open(entry.id, password: "other") }
        let copy = try await store.open(entry.id, password: "synthetic case")
        #expect(copy.key != nil && copy.file.map.title == file.map.title)
        for url in try FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil) {
            let bytes = try Data(contentsOf: url)
            #expect(bytes.range(of: Data("Community lab".utf8)) == nil)
        }
    }

    @Test func corruptAndStale() async throws {
        defer { clean() }
        let lib = MapLibrary(at: base)
        let capture = try LibraryCapture(template: example())
        await #expect(throws: LibraryError.name) {
            try await lib.add(capture, label: LibraryLabel("  "), revision: 0)
        }
        let index = try await lib.add(capture, label: LibraryLabel("Lab"), revision: 0)
        let entry = try #require(index.entries.first)
        let blob = base.appending(path: entry.id.uuidString + ".item")
        let catalog = base.appending(path: "Index.json")
        let info = try Data(contentsOf: catalog)
        let backup = try Data(contentsOf: blob)
        try Data([5, 4, 3]).write(to: blob)
        await #expect(throws: LibraryError.damaged) { try await lib.open(entry.id) }
        await #expect(throws: LibraryError.damaged) {
            try await lib.update(.duplicate(entry.id, "Other"), revision: index.revision)
        }
        #expect(try Data(contentsOf: catalog) == info)
        try FileManager.default.removeItem(at: blob)
        try FileManager.default.createSymbolicLink(at: blob, withDestinationURL: catalog)
        await #expect(throws: LibraryError.damaged) { try await lib.open(entry.id) }
        try FileManager.default.removeItem(at: blob)
        try backup.write(to: blob)
        let canceled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await lib.update(.favorite(entry.id, true), revision: index.revision)
        }
        await #expect(throws: CancellationError.self) { try await canceled.value }
        #expect(try await lib.index() == index)
        var raw = try #require(try JSONSerialization.jsonObject(with: info) as? [String: Any])
        raw["version"] = 777
        try JSONSerialization.data(withJSONObject: raw).write(to: catalog)
        await #expect(throws: MapError.unsupportedVersion) { try await lib.index() }
        try Data("broken".utf8).write(to: catalog)
        await #expect(throws: LibraryError.damaged) {
            try await lib.add(capture, label: LibraryLabel("Lab"), revision: index.revision)
        }
        #expect(try Data(contentsOf: catalog) == Data("broken".utf8))
    }
}
