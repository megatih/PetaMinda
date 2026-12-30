import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct LegacyOutlineTests {
    @Test func orderedBranchTable() throws {
        let xml = Data(
            """
            <export><mindmap mindmap_root_node="p" name="Plan" imindmap_major_version="4"/>
            <branches>
            <branch id="a" parent_id="p" branch_order="2" name="Review" text="notes" branch_colour="-65536"
            branch_is_collapsed="1" font_name="Arial" font_size="20" branch_text_colour="-16776961"/>
            <branch id="b" parent_id="a" name="Repeat" task_start_date="2026-03-02 08:00:00" task_end_date="2026-03-02 10:00:00"
            task_percent_complete="57" task_priority="3"/>
            <branch id="p" parent_id="0" name="Plan"/>
            <branch id="c" parent_id="p" branch_order="1" name="Create"/>
            </branches>
            <relationship_arrow relationship_arrow_source_id="b" relationship_arrow_target_id="c" name="return"/>
            </export>
            """.utf8)
        let archive = try MapArchive.pack(["map/data.xml": xml, "Preview.jpg": Data([1, 2])])
        let result = try OutlineReader.read(archive, pathExtension: "imm")
        let map = result.file.map
        #expect(result.format == .legacy && result.notices.contains(.experimental))
        #expect(map.ideas.map(\.title) == ["Plan", "Create", "Review", "Repeat"])
        let review = map.ideas[2]
        #expect(review.style.ink == "#FF0000" && review.style.text == "#0000FF" && review.collapsed)
        #expect(
            review.style.fontFamily == "Arial" && review.style.fontSize == 20
                && review.content.note?.text == "notes")
        #expect(map.ideas[3].parent == review.id && map.ideas[3].task?.progress == 57)
        #expect(map.connections.first?.from == map.ideas[3].id && map.connections.first?.to == map.ideas[1].id)
        #expect(result.file.resources.isEmpty)
    }

    @Test func legacyXML() throws {
        let samples: [(OutlineFormat, String, String, String)] = [
            (
                .iThoughts, "itmz", "mapdata.xml",
                """
                <iThoughts><topics><topic uuid="a" txt="Future"><topic uuid="b" txt="Learn" note="Sketch">
                <topic uuid="c" txt="Share" link="https://example.org/"/></topic></topic></topics></iThoughts>
                """
            ),
            (
                .mindGenius, "mgmx", "Map.xml",
                """
                <MindGenius><Map><Branches><Branch ID="a" Text="Future"><Branches><Branch ID="b" Text="Learn">
                <Notes><p>Sketch</p></Notes><Branch ID="c" Text="Share"><Hyperlink URL="https://example.org/"/>
                </Branch></Branch></Branches></Branch></Branches></Map></MindGenius>
                """
            ),
            (
                .conceptDraw, "cdmz", "Document.xml",
                """
                <cd:Document xmlns:cd="urn:cd"><cd:Pages><cd:Page><cd:Topics>
                <cd:Topic ID="b" ParentID="a"><cd:Text>Learn</cd:Text><cd:Note>Sketch</cd:Note></cd:Topic>
                <cd:Topic ID="a"><cd:Text>Future</cd:Text></cd:Topic>
                <cd:Topic ID="c" ParentID="b" Link="https://example.org/"><cd:Text>Share</cd:Text></cd:Topic>
                </cd:Topics></cd:Page></cd:Pages></cd:Document>
                """
            ),
            (
                .iMindQ, "dmmx", "map/content.xml",
                """
                <MindMap><RootTopic Id="a"><Title>Future</Title><Subtopics><Topic Id="b" Title="Learn" Notes="Sketch">
                <Topic Id="c" Title="Share" Href="https://example.org/"/></Topic></Subtopics></RootTopic></MindMap>
                """
            ),
        ]
        for (type, ext, path, source) in samples {
            let xml = Data(source.utf8)
            for data in [xml, try MapArchive.pack([path: xml])] {
                let result = try OutlineReader.read(data, pathExtension: ext)
                #expect(result.format == type)
                #expect(result.notices.contains(.experimental))
                try check(result.file)
            }
        }
    }

    @Test func meister() throws {
        let nested = Data(
            """
            {"root":{"id":2,"title":"Future","children":[
            {"id":3,"title":"Learn","note":"Sketch","children":[
            {"id":4,"title":"Share","link":"https://example.org/","image":"https://example.org/photo.jpg"}]}]},
            "connections":[{"from":4,"to":2,"title":"Check"}]}
            """.utf8)
        let archive = try MapArchive.pack(["map.json": nested])
        let first = try OutlineReader.read(archive, pathExtension: "mind")
        #expect(first.format == .mindMeister && first.notices.contains(.incomplete))
        #expect(first.file.resources.isEmpty && first.file.map.connections.first?.title == "Check")
        try check(first.file)
        let flat = Data(
            """
            {"ideas":[{"id":1,"title":"Future"},{"id":2,"parent_id":1,"title":"Learn","notes":"Sketch"},
            {"id":3,"parent_id":2,"title":"Share","url":"https://example.org/"}]}
            """.utf8)
        try check(OutlineReader.read(flat, pathExtension: "mind").file)
    }
    func check(_ source: MapFile) throws {
        let items = source.map.ideas
        #expect(items.map(\.title) == ["Future", "Learn", "Share"])
        try #require(items.count == 3)
        #expect(items[1].parent == items[0].id && items[2].parent == items[1].id)
        #expect(items[1].content.note?.text == "Sketch")
        #expect(items[2].content.links.first?.address == "https://example.org/")
        var file = source
        try file.map.modify(items[1].id) { $0.title = "Create" }
        let read = try NativePackage.decode(NativePackage.encode(file))
        #expect(read == file && read.map.ideas[1].title == "Create" && source.map.ideas[1].title == "Learn")
    }
    @Test func rejected() throws {
        for xml in [
            "<map><branch id=\"1\" parent_id=\"2\" name=\"X\"/></map>",
            "<map><branch id=\"1\" name=\"A\"/><branch id=\"1\" name=\"B\"/></map>",
            "<map><branch id=\"2\" parent_id=\"1\" name=\"A\"/><branch id=\"1\" parent_id=\"2\" name=\"B\"/></map>",
            "<map><branch id=\"1\" name=\"Main\"/><branch id=\"2\" parent_id=\"2\" name=\"A\"/></map>",
            "<map><branch id=\"1\"/></map>",
            "<unrelated><item>entry</item></unrelated>",
        ] {
            #expect(throws: (any Error).self) { try OutlineReader.read(Data(xml.utf8), pathExtension: "imm") }
        }
        for ext in ["mgmx", "cdmz", "dmmx", "itmz", "imm", "mind"] {
            #expect(throws: (any Error).self) { try OutlineReader.read(Data("{}".utf8), pathExtension: ext) }
            #expect(throws: (any Error).self) {
                try OutlineReader.read(MapArchive.pack(["empty": Data()]), pathExtension: ext)
            }
        }
    }
}
