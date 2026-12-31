import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaFiles

struct IMXExportTests {
    func example() throws -> MapFile {
        var map = MindMap(title: "地図 <sun> & \"sea\"", id: "r")
        var open = Idea(id: "b", parent: "r", title: "Reef \n回復", position: CGPoint(x: 312, y: 82))
        open.incomingID = "line"
        open.guides = [CGPoint(x: 77, y: 15), CGPoint(x: 155, y: 106)]
        open.icons = ["symbol.tick"]
        open.style.ink = "#AC42F0"
        open.style.underline = true
        open.style.italic = true
        open.style.layer = 8
        open.order = 3
        var box = Idea(id: "x", parent: "b", kind: .box, title: "Deep blue", position: CGPoint(x: 510, y: 27))
        box.size = CGSize(width: 184, height: 52)
        box.incomingID = "box-line"
        box.guides = [CGPoint(x: 328, y: 18)]
        var italic = box.style
        italic.italic = true
        box.labelRuns = [LabelRun("Deep ", style: box.style), LabelRun("blue", style: italic)]
        map.ideas += [open, box]
        var relation = Connection(id: "echo", from: "r", to: "x")
        relation.title = "a < b"
        relation.points = [CGPoint(x: 130, y: -65)]
        map.connections = [relation]
        return MapFile(map: map)
    }

    @Test func editingFieldsInCollections() throws {
        var file = try example()
        file.map.ideas[1].pinned = true
        file.map.ideas[1].style.spacing = 2.5
        file.map.ideas[1].diagram.importance = 3
        file.map.ideas[1].spatial.object = .planet
        file.map.ideas[1].icons = ["emoji:🌏"]
        file.map.space.sky = .dawn
        file.map.diagrams.compact = true
        file.map.savedFilters = [SavedFilter(name: "Ocean", search: MapSearch("blue"))]
        file.map.boundaries = [Boundary(members: ["b", "x"], title: "Zones")]
        file.map.connections[0].paint.route = .horizontalCurve
        let start = ScheduleTime(seconds: 1_700_000_000)
        var task = PlanItem(start: start, finish: try start.adding(3600))
        task.status = .atRisk
        task.inTimeMap = false
        file.map.ideas[1].task = task
        try task.shift(7200)
        task.predecessors = [TaskDependency(source: "b", lag: 300)]
        file.map.ideas[2].task = task
        try file.map.storeDeck(file.map.suggestedDeck())
        let id = UUID()
        file.map.ideas[1].content.links = [
            MapLink(name: "Read more", kind: .web, address: "https://example.org"),
            MapLink(name: "Private destination", kind: .file, localID: id),
        ]
        let bytes = Data("Observation".utf8)
        let note = try file.attach(bytes, name: "Field.txt", to: "b")
        file.resources["media/unrelated"] = Data("Unrelated".utf8)
        let first = try IMXWriter.write(file)
        #expect(first.notices.contains(.layouts) && first.notices.contains(.localLinks))
        #expect(first.notices.contains(.deck) && first.notices.contains(.boundary))
        let archive = try IMXWriter.collection([CatalogCopy(title: "Water", map: first)])
        let entry = try #require(IMXReader.collection(archive.data).first)
        var data = entry.data
        for _ in 0..<2 {
            let copy = try IMXReader.read(data)
            let branch = try #require(copy.map.idea("b"))
            #expect(branch.pinned && branch.style.spacing == 2.5 && branch.diagram.importance == 3)
            #expect(branch.spatial.object == .planet && branch.icons == ["emoji:🌏"])
            #expect(copy.map.space == file.map.space && copy.map.diagrams == file.map.diagrams)
            #expect(copy.map.boundaries == file.map.boundaries && copy.map.savedFilters == file.map.savedFilters)
            #expect(copy.map.connections[0].appearance == file.map.connections[0].appearance)
            #expect(copy.map.presentations == file.map.presentations)
            #expect(copy.map.idea("x")?.task == task && branch.task == file.map.ideas[1].task)
            #expect(branch.content.links.map(\.name) == ["Read more", "Field.txt"])
            let key = try #require(note.resourceKey)
            #expect(copy.resources[key] == bytes)
            let parts = try MapArchive.unpack(data)
            for member in parts.values {
                #expect(member.range(of: Data(id.uuidString.utf8)) == nil)
                #expect(member.range(of: Data("Unrelated".utf8)) == nil)
            }
            data = try IMXWriter.write(copy).data
        }
        var altered = try MapArchive.unpack(data)
        altered["data.xml"]?.append(32)
        #expect(throws: MapError.invalidFile) { try IMXReader.read(MapArchive.pack(altered)) }
        altered["petaminda/edits.json"] = nil
        let standard = try IMXReader.read(MapArchive.pack(altered))
        #expect(standard.map.idea("x")?.task == task)
        #expect(standard.map.idea("b")?.style.spacing == 2.5)
        #expect(standard.map.idea("b")?.content.links.first?.name == "Read more")
        #expect(standard.map.boundaries.isEmpty)
    }

    @Test func malformedSupplement() throws {
        var file = try example()
        file.map.arrangement.snap = true
        file.map.space.saved = Orbit()
        var span = NoteSpan("A field note")
        span.link = "file:///private/note.txt"
        file.map.ideas[1].content.note = MapNote([span])
        let link = try file.attach(Data("reading".utf8), name: "Read.txt", to: "b")
        let key = try #require(link.resourceKey)
        let output = try IMXWriter.write(file)
        #expect(output.notices.contains(.editingData) && output.notices.contains(.embeddedMedia))
        let clean = try IMXReader.read(output.data)
        #expect(clean.map.arrangement.snap && clean.map.space.saved == Orbit())
        #expect(clean.map.idea("b")?.content.note?.spans.first?.link == nil)
        let path = "petaminda/edits.json"
        var archive = try MapArchive.unpack(output.data)
        let bytes = try #require(archive[path])
        #expect(bytes.range(of: Data("file:///private".utf8)) == nil)
        for (source, replacement) in [
            ("\"version\":1", "\"version\":2"),
            ("\"kind\":\"attachment\"", "\"kind\":\"file\""),
            ("\"details\":{\"b\"", "\"details\":{\"unknown\""),
        ] {
            let changed = String(decoding: bytes, as: UTF8.self).replacingOccurrences(of: source, with: replacement)
            try #require(Data(changed.utf8) != bytes)
            archive[path] = Data(changed.utf8)
            #expect(throws: MapError.invalidFile) { try IMXReader.read(MapArchive.pack(archive)) }
        }
        archive[path] = bytes
        archive[key] = Data("substituted".utf8)
        #expect(throws: MapError.invalidFile) { try IMXReader.read(MapArchive.pack(archive)) }
    }

    @Test func newMap() throws {
        let file = try example()
        let export = try IMXWriter.write(file)
        let members = try MapArchive.unpack(export.data)
        #expect(Set(members.keys) == ["data.xml", "mapmeta.xml", "mapappmeta.xml"])
        let copy = try IMXReader.read(export.data)
        #expect(copy.map.metadata["model"] == "6.0.0")
        #expect(copy.map.containerIDs.count == 2)
        #expect(copy.map.title == file.map.title)
        let b = try #require(copy.map.idea("b"))
        #expect(b.incomingID == "line" && b.order == 3 && b.parent == "r")
        #expect(b.title == "Reef \n回復")
        #expect(b.style.ink == "#AC42F0" && b.style.italic && b.style.underline && b.style.layer == 8)
        #expect(b.icons == ["symbol.tick"])
        let box = try #require(copy.map.idea("x"))
        #expect(box.position == file.map.ideas[2].position && box.size == file.map.ideas[2].size)
        #expect(box.kind == .box && box.styledTitle?.last?.italic == true)
        let layout = try BranchLayout(copy.map)
        for item in [b, box] {
            let guides = try #require(file.map.idea(item.id)?.guides)
            let read = layout.handles(for: item)
            #expect(guides.count == read.count && zip(guides, read).allSatisfy { $0.distance(to: $1) < 0.001 })
        }
        let arrow = try #require(copy.map.connections.first)
        #expect(arrow.title == "a < b" && arrow.id == "echo")
        let target = try #require(arrow.points.first)
        #expect(
            BranchLayout.resolve(target, from: .zero, to: box.position).distance(to: CGPoint(x: 130, y: -65))
                < 0.001)
    }
    @Test func retainSourceAndEdit() throws {
        var file = try IMXReader.read(MapArchive.pack(fixture(graph)))
        let before = file
        file.resources["data/not-referenced"] = Data([21])
        file.resources["media/private.key"] = Data([22])
        let original = try IMXWriter.write(file)
        let first = try IMXReader.read(original.data)
        #expect(first.map.ideas == before.map.ideas)
        #expect(first.map.pictures == before.map.pictures)
        #expect(first.map.connections == before.map.connections)
        #expect(first.resources["data/55"] == before.resources["data/55"])
        #expect(first.resources["data/56"] == before.resources["data/56"])
        #expect(first.resources["media/private.key"] == nil && first.resources["data/not-referenced"] == nil)
        try file.map.modify("b") {
            $0.title = "改訂 > 3 & 4"; $0.richTitle = nil; $0.style.text = "#F31312"
        }
        let created = try file.map.add(to: "b", title: "New")
        file.map.pictures.removeAll { $0.id == "app" }
        let second = try IMXReader.read(IMXWriter.write(file).data)
        #expect(second.map.metadata["model"] == before.map.metadata["model"])
        #expect(second.map.idea("b")?.title == "改訂 > 3 & 4")
        #expect(second.map.idea("b")?.style.text == "#F31312")
        #expect(second.map.idea(created)?.parent == "b")
        #expect(second.map.idea("c") == before.map.idea("c"))
        #expect(second.resources["data/56"] == nil)
        #expect(file.resources["data.xml"] == before.resources["data.xml"])
    }

    @Test func localMarkerAndCatalogDisplay() throws {
        var file = try example()
        try file.map.toggleIcon("symbols.tick", on: ["r"])
        let copy = try IMXWriter.write(file)
        var decoded = try IMXReader.read(copy.data)
        #expect(decoded.map.ideas[0].icons == ["com.thinkbuzan.i18n.iconlibrary.icons.symbols.tick"])
        try decoded.map.toggleIcon("symbols.tick", on: ["r"])
        #expect(decoded.map.ideas[0].icons.isEmpty)
        let catalog = Data(
            """
            <Templates><Categories><Category id="c" name="分類"><SubCategory id="s" name="部"/></Category></Categories>
            <TemplateFiles><TemplateFile filename="A/one.imx" category="c" subcategory="s" name="春" description="花"/>
            <TemplateFile filename="../bad.imx" name="X"/></TemplateFiles></Templates>
            """.utf8)
        let data = try MapArchive.pack(["templates.xml": catalog, "A/one.imx": copy.data])
        let result = try IMXReader.collection(data)
        #expect(result.count == 1)
        #expect(result.first?.id == "A/one.imx" && result.first?.category == "分類")
        #expect(result.first?.subcategory == "部" && result.first?.title == "春" && result.first?.summary == "花")
    }
    @Test func checkedMarkupAndCatalog() throws {
        let file = try example()
        let copy = try IMXWriter.write(file)
        let a = CatalogCopy(title: "空 & sea", category: "Lesson", subcategory: "Day 1", map: copy)
        let archive = try IMXWriter.collection([a, a])
        let members = try MapArchive.unpack(archive.data)
        let xml = try XMLTree.read(#require(members["templates.xml"]))
        let files = try #require(xml.child("TemplateFiles"))
        #expect(files.children.count == 2 && xml.child("Categories")?.children.count == 1)
        for entry in files.children {
            let path = try entry.required("filename")
            #expect(members[path] == copy.data)
        }
        let entries = try IMXReader.collection(archive.data)
        #expect(entries.count == 2)
        #expect(try IMXReader.read(entries[0].data).map.title == file.map.title)
        #expect(throws: MapError.invalidFile) { try IMXWriter.collection([]) }
        #expect(throws: MapError.invalidFile) { try IMXWriter.collection([CatalogCopy(title: "../x", map: copy)]) }
        #expect(throws: MapError.invalidFile) { try IMXWriter.write(MapFile(map: MindMap(title: "Bad\u{1}"))) }
        #expect(throws: MapError.invalidFile) { try IMXWriter.write(file) { _ in Data([0]) } }
        #expect(throws: CancellationError.self) { try IMXWriter.write(file) { _ in throw CancellationError() } }
    }
}
