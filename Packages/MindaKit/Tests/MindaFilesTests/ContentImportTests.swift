import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct ContentImportTests {
    @Test func interchangeAndNative() throws {
        let fields = #"""
            <property key="com.thinkbuzan.gaia.cell.notes"><Notes><![CDATA[<html><p>Listen <b>closely</b></p><p>録音</p></html>]]></Notes></property>
            <propertylist key="com.thinkbuzan.gaia.entities.Comment"><property><Comment author="Sound" time="1751000000000">Take two</Comment></property></propertylist>
            <propertylist key="com.thinkbuzan.gaia.cell.hyperlinks">
            <property><hyperlink preview="true" autoplay="false"><linkType>WEB</linkType><link>https://example.org</link></hyperlink></property>
            <property><hyperlink><linkType>EMAIL</linkType><link>mailto:guest@example.org</link></hyperlink></property>
            <property><hyperlink><linkType>FILE</linkType><link>x:/piano.pdf</link></hyperlink></property>
            <property><hyperlink><linkType>WEB</linkType><link>custom://test</link></hyperlink></property>
            </propertylist>
            <propertylist key="com.thinkbuzan.gaia.cell.audionotes2"><property><AudioNotes><id>clip</id><description>Verse</description><duration>3.5</duration></AudioNotes></property></propertylist>
            <propertylist key="com.thinkbuzan.gaia.cell.tags"><property><tag name="Sounds" id="1" colour="#4567ab"/></property><property><tag name="Viola" id="2" parentid="1" colour="-65536"/></property></propertylist>
            """#
        var items = fixture(
            graph.replacingOccurrences(of: "</properties>", with: fields + "</properties>"),
            metadata: meta.replacingOccurrences(of: "iconsVisible", with: "linksVisible=\"false\" iconsVisible"))
        items["data/clip.wav"] = Data([3])
        let file = try IMXReader.read(MapArchive.pack(items))
        let content = try #require(file.map.idea("b")).content
        #expect(content.note?.text == "Listen closely\n録音")
        #expect(content.note?.spans.last?.label.bold == false)
        #expect(content.note?.spans[1].label.bold == true)
        #expect(content.comments.first?.text == "Take two")
        #expect(content.comments.first?.author == "Sound")
        #expect(content.comments.first?.date.timeIntervalSince1970 == 1_751_000_000)
        #expect(content.links.map(\.kind) == [.web, .email, .unresolved, .unresolved, .audio])
        #expect(content.links.first?.preview == true && content.links.first?.autoplay == false)
        #expect(content.links.last?.resourceKey == "data/clip.wav")
        #expect(file.map.tags.count == 2)
        #expect(file.map.tags.last?.group == "Sounds")
        #expect(content.tagIDs == file.map.tags.map(\.id))
        #expect(Set(content.indicators) == [.tags, .links, .notes, .audio, .comments])
        #expect(file.map.hiddenDetails == [.links])
        let saved = try NativePackage.encode(file)
        #expect(try NativePackage.decode(saved) == file)
    }

    @Test func unresolvedContentRemainsInert() throws {
        let extra = #"""
            <property key="com.thinkbuzan.gaia.cell.notes"><Notes>Plain UTF-8</Notes></property>
            <propertylist key="com.thinkbuzan.gaia.cell.audionotes2"><property><AudioNotes><id>missing</id></AudioNotes></property></propertylist>
            """#
        let file = try IMXReader.read(
            MapArchive.pack(
                fixture(graph.replacingOccurrences(of: "</properties>", with: extra + "</properties>"))))
        #expect(file.map.idea("a")?.content.note?.text == "Plain UTF-8")
        #expect(file.map.idea("a")?.content.links.first?.kind == .unresolved)
    }
}
