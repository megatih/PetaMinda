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
