import Foundation
import MindaCore
import Testing
import zlib
@testable import MindaFiles

struct ArchiveOutlineTests {
    // Tiny raster used only to check local references.
    let image = Data(
        base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFAAH/VscvDQAAAABJRU5ErkJggg==")!
    @Test func manager() throws {
        let xml = Data(
            """
            <ap:Map xmlns:ap="urn:application" xmlns:cor="urn:core">
            <ap:OneTopic><ap:Topic OId="0"><ap:Text PlainText="Sketches"/>
            <ap:SubTopics><ap:Topic OId="m"><ap:Text PlainText="Leaf"><ap:Font Name="Menlo" Size="18" Bold="true"/></ap:Text>
            <ap:TopicViewGroup Collapsed="true"/>
            <ap:NotesGroup><ap:NotesXhtmlData PreviewPlainText="Include a scale"/></ap:NotesGroup>
            <ap:Hyperlink Url="https://example.org/"/>
            <ap:Task StartDate="2028-02-20T12:00:00Z" DeadlineDate="2028-02-21T14:10:00Z" TaskPercentage="40" TaskPriority="2"/>
            <ap:OneImage><ap:Image><ap:ImageData><cor:Uri>mmarch://Pictures/leaf.png</cor:Uri></ap:ImageData></ap:Image></ap:OneImage>
            </ap:Topic></ap:SubTopics>
            <ap:FloatingTopics><ap:Topic OId="n"><ap:Text PlainText="Flowers"/></ap:Topic></ap:FloatingTopics>
            </ap:Topic></ap:OneTopic>
            <ap:Relationships><ap:Relationship>
            <ap:ConnectionGroup><ap:Connection><cor:ObjectReference OIdRef="n"/></ap:Connection></ap:ConnectionGroup>
            <ap:ConnectionGroup><ap:Connection><cor:ObjectReference OIdRef="m"/></ap:Connection></ap:ConnectionGroup>
            </ap:Relationship></ap:Relationships></ap:Map>
            """.utf8)
        let bytes = try MapArchive.pack(["Document.xml": xml, "Pictures/leaf.png": image])
        let file = try OutlineReader.read(bytes, pathExtension: "mmap").file
        let items = file.map.ideas
        #expect(items.map(\.title) == ["Sketches", "Leaf", "Flowers"])
        #expect(items[1].collapsed && items[1].style.fontFamily == "Menlo" && items[1].style.bold)
        #expect(items[1].content.note?.text == "Include a scale" && items[1].content.links.first?.kind == .web)
        #expect(items[1].task?.progress == 40 && items[1].task?.priority == 2)
        #expect(items[1].task?.finish.stamp == "2028-02-21 14:10:00")
        #expect(file.map.pictures.first?.owner == items[1].id && file.resources.values.first == image)
        #expect(file.map.connections.first?.from == items[2].id && file.map.connections.first?.to == items[1].id)
        #expect(try NativePackage.decode(NativePackage.encode(file)) == file)
        let withoutImage = try OutlineReader.read(xml, pathExtension: "mmap")
        #expect(withoutImage.notices.contains(.incomplete) && withoutImage.file.map.pictures.isEmpty)
        #expect(throws: (any Error).self) {
            try OutlineReader.read(MapArchive.pack(["meta.xml": xml]), pathExtension: "mmap")
        }
    }
    @Test func xmindXML() throws {
        let xml = Data(
            """
            <xmap-content xmlns:xlink="urn:x" xmlns:xhtml="urn:h">
            <sheet><topic id="a"><title>School</title><children><topics type="attached">
            <topic id="b" xlink:href="https://example.org" branch="folded">
            <title>Stage</title><notes><plain>Prepare</plain></notes>
            <xhtml:img xhtml:src="xap:resources/one.png"/>
            </topic></topics><topics type="detached"><topic id="c"><title>Pass</title></topic></topics>
            </children></topic>
            <relationships><relationship end1="b" end2="c"><title>next</title></relationship>
            <relationship end1="c" end2="unknown"/></relationships></sheet>
            </xmap-content>
            """.utf8)
        let data = try MapArchive.pack(["content.xml": xml, "resources/one.png": image])
        let result = try OutlineReader.read(data, pathExtension: "xmind")
        #expect(result.format == .xmind && result.notices.contains(.incomplete))
        let map = result.file.map
        #expect(map.ideas.map(\.title) == ["School", "Stage", "Pass"])
        #expect(map.ideas[1].collapsed && map.ideas[1].content.note?.text == "Prepare")
        #expect(map.ideas[1].content.links.first?.address == "https://example.org")
        #expect(map.connections.first?.title == "next" && map.connections.first?.to == map.ideas[2].id)
        #expect(map.pictures.first?.owner == map.ideas[1].id)
        #expect(throws: MapError.unsupportedVersion) {
            try OutlineReader.read(
                MapArchive.pack(["META-INF/encryption.xml": Data(), "content.xml": xml]), pathExtension: "xmind")
        }
    }
    @Test func xmindJSON() throws {
        let source = Data(
            """
            [{"rootTopic":{"id":"a","title":"Bays","children":{"attached":[{"id":"b","title":"東","href":"https://example.org","notes":{"plain":{"content":"view"}}}],
            "detached":[{"id":"c","title":"西","image":{"src":"xap:resources/one.png"}}]}},
            "relationships":[{"end1Id":"b","end2Id":"c","title":"walk"}]},
            {"rootTopic":{"id":"a","title":"Tide"}}]
            """.utf8)
        let data = try MapArchive.pack(["content.json": source, "content.xml": Data(), "resources/one.png": image])
        let file = try OutlineReader.read(data, pathExtension: "XMind", title: "Study").file
        let map = file.map
        #expect(map.ideas.map(\.title) == ["Study", "Bays", "東", "西", "Tide"])
        #expect(map.connections.first?.title == "walk" && map.connections.first?.to == map.ideas[3].id)
        #expect(map.ideas[2].content.note?.text == "view")
        #expect(map.pictures.first?.owner == map.ideas[3].id)
        #expect(throws: (any Error).self) {
            try OutlineReader.read(MapArchive.pack(["content.json": Data("[{}]".utf8)]), pathExtension: "xmind")
        }
    }
}
