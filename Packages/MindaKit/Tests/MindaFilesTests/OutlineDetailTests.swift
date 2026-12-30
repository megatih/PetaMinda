import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import MindaFiles

struct OutlineDetailTests {
    @Test func archiveDocuments() throws {
        let document = Data(
            """
            <Map><OneTopic><Topic OId="s"><Text PlainText="Plan"/>
              <SubTopics><Topic OId="t"><Text PlainText="Library"><Font Family="Palatino" Size="19"/></Text>
              <Color FillColor="#125A74"/><OneBoundary><Boundary><Text PlainText="Enclosed"/></Boundary></OneBoundary>
              <AttachmentGroup>
                <AttachmentData FileName="Notes.txt"><Uri>mmarch://local/part%201.txt</Uri></AttachmentData>
                <AttachmentData FileName="Copy.txt"><Uri>mmarch://local/part%201.txt</Uri></AttachmentData>
                <AttachmentData FileName="Online"><Uri>https://example.org</Uri></AttachmentData>
                <AttachmentData FileName="../Test"><Uri>mmarch://local/part%201.txt</Uri></AttachmentData>
              </AttachmentGroup>
              </Topic></SubTopics></Topic></OneTopic></Map>
            """.utf8)
        let part = Data("Read before editing".utf8)
        let archive = try MapArchive.pack(["Document.xml": document, "local/part 1.txt": part])
        let result = try OutlineReader.read(archive, pathExtension: "mmap")
        let branch = try #require(result.file.map.ideas.last)
        #expect(branch.style.fontFamily == "Palatino" && branch.style.fill == "#125A74")
        #expect(branch.content.links.map(\.name) == ["Notes.txt", "Copy.txt"])
        #expect(branch.content.links.allSatisfy { $0.kind == .attachment })
        #expect(result.file.resources.count == 1 && result.file.resources.values.first == part)
        #expect(result.notices.contains(.incomplete))
        #expect(result.file.map.boundaries.first?.title == "Enclosed")
        #expect(try NativePackage.decode(NativePackage.encode(result.file)) == result.file)
    }

    @Test func inclusiveRanges() throws {
        let xml = Data(
            """
            <xmap-content><sheet><topic><title>Waterways</title>
            <boundaries><boundary range="(0,1)"><title>Nature</title></boundary><boundary range="(1,1)"/>
            <boundary range="(0,3)"/><boundary range="(-2,1)"/><boundary range="(2,0)"/></boundaries>
            <children><topics type="attached">
              <topic><title>Reeds</title><children><topics><topic><title>Ponds</title></topic></topics></children></topic>
              <topic><title>Birds</title></topic>
            </topics><topics type="detached"><topic><title>Map key</title></topic></topics></children>
            </topic></sheet></xmap-content>
            """.utf8)
        let json = Data(
            """
            [{"rootTopic":{"title":"Waterways","boundaries":[{"range":"(0,1)","title":"Nature"},{"range":"(1,1)"},{"range":"(0,2)"},{"range":"(1,"}],
              "children":{"attached":[{"title":"Reeds","children":{"attached":[{"title":"Ponds"}]}},{"title":"Birds"}],"detached":[{"title":"Map key"}]}}}]
            """.utf8)
        for (path, data) in [("content.xml", xml), ("content.json", json)] {
            let result = try OutlineReader.read(MapArchive.pack([path: data]), pathExtension: "xmind")
            let map = result.file.map
            try #require(map.boundaries.count == 2)
            #expect(map.boundaries[0].members == [map.ideas[1].id, map.ideas[3].id])
            #expect(map.boundaries[0].title == "Nature" && map.boundaries[0].includesDescendants)
            #expect(map.boundaries[1].members == [map.ideas[3].id])
            #expect(result.notices.contains(.incomplete))
            let scene = try MapScene(result.file)
            #expect(!scene.frame(for: .boundary(map.boundaries[0].id)).isNull)
        }
    }

    @Test func perBranchBoundaries() throws {
        let nova = Data(
            """
            <NMMap><root><NMMapBranch><hasBoundary>YES</hasBoundary>
              <enclosedTextArea><NMGraphic><text><NSAttributedString>
                <string>Outline</string><formatting><NMWinFontAttributeName>
                <NMWinFont><name>Menlo</name><size>17</size><italic>YES</italic></NMWinFont>
                </NMWinFontAttributeName><NSForegroundColorAttributeName><NSColor>
                <redComponent>1</redComponent><greenComponent>0.5</greenComponent><blueComponent>0</blueComponent>
                </NSColor></NSForegroundColorAttributeName></formatting>
              </NSAttributedString></text></NMGraphic></enclosedTextArea>
            </NMMapBranch></root></NMMap>
            """.utf8)
        let file = try OutlineReader.read(nova, pathExtension: "nmind").file
        let topic = try #require(file.map.ideas.first)
        #expect(topic.style.fontFamily == "Menlo" && topic.style.italic && topic.style.text == "#FF8000")
        #expect(file.map.boundaries.first?.members == [topic.id])
        let source = Data("<Map><Topic id=\"r\" Title=\"Outline\"><Boundary Title=\"Scope\"/></Topic></Map>".utf8)
        for ext in ["mgmx", "dmm"] {
            let value = try OutlineReader.read(source, pathExtension: ext).file
            #expect(value.map.boundaries.first?.title == "Scope")
        }
    }

    @Test func fromVersionFourToCopy() throws {
        let older = LegacyMapTests()
        var source = try older.decode(older.base).file
        let id = source.map.ideas[1].id
        try source.map.modify(id) { $0.title = "Ready to ship" }
        let copy = try IMXReader.read(IMXWriter.write(source).data)
        #expect(copy.map.ideas.count == 3)
        #expect(copy.map.idea(id)?.position == source.map.idea(id)?.position)
        #expect(copy.map.idea(id)?.title == "Ready to ship")
        #expect(copy.map.idea(id)?.task?.duration == 3600)
        #expect(try MapScene(copy).regions.count == 3)
    }
}
