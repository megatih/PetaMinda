import CoreGraphics
import Foundation
import MindaCore
import Testing
@testable import MindaFiles

let graph = #"""
    <mmGraphModel><root>
    <mxCell id="0"/><mxCell id="1" parent="0"/>
    <branch id="incoming" source="a" target="b" parent="1" style="fontFamily=Helvetica;fontSize=19;fontStyle=7;strokeColor=#8e32a0;startWidth=28;endWidth=2;branchLabelAlign=end">
    <properties>
    <property key="com.thinkbuzan.gaia.cell.text">Learn &amp; build  </property>
    <property key="com.thinkbuzan.gaia.cell.order">3</property>
    <property key="label"><HTMLLabel><![CDATA[<p>Learn &amp; build</p>]]></HTMLLabel></property>
    <propertylist key="com.thinkbuzan.gaia.cell.icons"><property>topic.tick</property></propertylist>
    </properties>
    <mxGeometry relative="1" x="0.5"><mxPoint as="sourcePoint" x="10" y="50"/><mxPoint as="targetPoint" x="310" y="150"/><Array as="points"><mxPoint x="124" y="119"/></Array></mxGeometry>
    </branch>
    <branchNode id="b" parent="1"><mxGeometry x="312.5" y="100"/></branchNode>
    <floatingIdea id="a" parent="1" style="shape=image;image=55;fillColor=white;fontColor=-16777216"><properties><property key="com.thinkbuzan.gaia.cell.text">学び</property></properties><mxGeometry x="-90" y="-40" width="180" height="80"/></floatingIdea>
    <branchBox id="c" parent="1" style="shape=boxCloud;strokeColor=#123456;fontColor=#654321"><properties><property key="com.thinkbuzan.gaia.cell.text">Share</property></properties><mxGeometry x="405" y="7" width="120" height="60"/></branchBox>
    <branch id="other" parent="1" source="b" target="c" style="strokeColor=#02845f"><mxGeometry/></branch>
    <image id="im" parent="incoming" style="image=55;rotation=-12;zIndex=2"><mxGeometry relative="1" x="0.25" y="-10" width="65" height="46"><mxPoint as="offset" x="1" y="-2"/></mxGeometry></image>
    <appcell id="app" parent="1" style="image=55"><properties><property key="editor">sheet</property><property key="com.thinkbuzan.spreadsheet">56</property></properties><mxGeometry x="100" y="300" width="200" height="160"/></appcell>
    <arrow id="link" source="c" target="a" parent="1" style="strokeColor=#1234ab;arrowStyle=dashed;strokeWidth=3"><mxGeometry relative="1"><Array as="points"><mxPoint x="0.5" y="-16"/></Array></mxGeometry></arrow>
    </root></mmGraphModel>
    """#

let meta = #"""
    <MapMeta Background="-1" MindMapModelVersion="5.1.0" iconsVisible="true">
    <Title value="Ideas"/><GraphicsOption shadows="true" branch_thickness="40,8,1"/><LayoutOption organicness="5"/>
    <ColorOption name="Studio"><Color code="-65536"/><Color code="#00aaaa"/></ColorOption>
    </MapMeta>
    """#

func fixture(_ xml: String = graph, metadata: String = meta) -> [String: Data] {
    [
        "data.xml": Data(xml.utf8), "mapmeta.xml": Data(metadata.utf8),
        "mapappmeta.xml": Data("<MapApplicationMeta/>".utf8), "future.xml": Data("<future/>".utf8),
        "data/55": Data([1, 2, 3]), "data/56": Data([4, 5]), "thumbnail.png": Data([0x89, 0x50]),
    ]
}

struct ImportTests {
    @Test func hiddenBranchesSurviveRoundTrips() throws {
        let invisible = graph.replacingOccurrences(
            of: "id=\"incoming\" source", with: "id=\"incoming\" visible=\"0\" source")
        let file = try IMXReader.read(MapArchive.pack(fixture(invisible)))
        let copy = try NativePackage.decode(NativePackage.encode(file))
        #expect(copy.map.ideas.count == 3)
        #expect(copy.map.idea("b")?.isHidden == true)
        #expect(try copy.map.index().visible == ["a"])
        var revealed = copy.map
        try revealed.modify("b") { $0.isHidden = false }
        #expect(try revealed.index().visible == ["a", "b", "c"])
    }

    @Test func paragraphLayout() {
        var idea = Idea(id: "a", parent: nil, kind: .central, title: "Green  projects")
        IMXStyle.applyRichLabel("<html><p><span>Green</span></p><p><span>projects</span></p></html>", to: &idea)
        #expect(idea.title == "Green\nprojects")
        idea.title = "Updated"
        IMXStyle.applyRichLabel("<html><p><span>Green</span></p><p><span>projects</span></p></html>", to: &idea)
        #expect(idea.title == "Updated")
    }

    @Test func spanAndPositionOverrides() throws {
        let styled = graph.replacingOccurrences(
            of: "<p>Learn", with: "<p><span style=\"color: #8a1259; font-family: Arial; font-size: 24pt\">Learn"
        )
        .replacingOccurrences(of: "build</p>", with: "build</span></p>")
        .replacingOccurrences(of: "branchLabelAlign=end", with: "align=center")
        let file = try IMXReader.read(MapArchive.pack(fixture(styled)))
        let idea = try #require(file.map.idea("b"))
        #expect(idea.style.alignment == "end")
        #expect(idea.style.fontFamily == "Arial" && idea.style.fontSize == 24)
        #expect(idea.style.text == "#8a1259")
        #expect(idea.richTitle?.contains("font-size: 24pt") == true)
        let malicious = styled.replacingOccurrences(of: "24pt", with: "-99pt")
        #expect(try IMXReader.read(MapArchive.pack(fixture(malicious))).map.idea("b")?.style.fontSize == 19)
    }

    @Test func legacyEdgeAndColor() throws {
        let legacy = graph.replacingOccurrences(
            of: "strokeColor=#1234ab", with: "edgeStyle=arrowEdgeStyle;strokeColor=ff1234ab"
        )
        .replacingOccurrences(of: "<mxGeometry relative=\"1\"><Array", with: "<mxGeometry><Array")
        let map = try IMXReader.read(MapArchive.pack(fixture(legacy))).map
        let link = try #require(map.connections.first)
        #expect(link.ink == "#1234ab")
        #expect(link.relative)
        #expect(IMXStyle.color("ffffffff", or: "") == "#ffffff")
        #expect(IMXStyle.color("-16777216", or: "") == "#000000")
    }

    @Test func graphImport() throws {
        let bytes = try MapArchive.pack(fixture())
        let result = try IMXReader.read(bytes)
        let map = result.map
        #expect(map.title == "学び")
        #expect(map.metadata["model"] == "5.1.0")
        #expect(map.theme.widths == [40, 8, 1])
        #expect(map.theme.shadows && map.theme.organic == 5)
        #expect(map.theme.palette == ["#FF0000", "#00aaaa"])
        #expect(map.theme.paper == "#FFFFFF")
        #expect(map.idea("a")?.position == .zero)
        #expect(map.idea("a")?.style.text == "#000000")
        #expect(map.containerIDs == ["0", "1"])
        let b = try #require(map.idea("b"))
        #expect(b.title == "Learn & build")
        #expect(b.attributes["labelSuffix"] == "  ")
        #expect(b.richTitle == "<p>Learn &amp; build</p>")
        #expect(b.parent == "a" && b.incomingID == "incoming")
        #expect(b.style.fontFamily == "Helvetica" && b.style.fontSize == 19)
        #expect(b.style.bold && b.style.italic && b.style.underline)
        #expect(b.style.ink == "#8e32a0" && b.style.startWidth == 28 && b.style.endWidth == 2)
        #expect(b.style.alignment == "end" && b.order == 3)
        #expect(b.position.x == 312.5 && b.guides == [CGPoint(x: 124, y: 119)])
        #expect(b.sourcePoint?.x == 10 && b.targetPoint?.y == 150)
        #expect(b.icons == ["topic.tick"])
        #expect(map.idea("c")?.kind == .box && map.idea("c")?.title == "Share")
        #expect(map.idea("c")?.position == CGPoint(x: 465, y: 37))
        #expect(map.pictures.first?.owner == "b" && map.pictures.first?.offset.y == -2)
        #expect(map.pictures.first?.rotation == -12 && map.pictures.first?.relative == true)
        #expect(map.pictures.last?.workbook == "data/56" && map.pictures.last?.owner == nil)
        #expect(map.connections.first?.width == 3 && map.connections.first?.points.count == 1)
        #expect(result.resources["thumbnail.png"] == nil)
        #expect(result.resources["future.xml"] == fixture()["future.xml"])
        #expect(try NativePackage.decode(NativePackage.encode(result)) == result)
    }

    @Test func collection() throws {
        let m1 = try MapArchive.pack(fixture())
        var second = fixture(metadata: meta.replacingOccurrences(of: "5.1.0", with: "6.0.0"))
        second.removeValue(forKey: "thumbnail.png")
        let m2 = try MapArchive.pack(second)
        let files = try IMXReader.collection(
            MapArchive.pack([
                "templates.xml": Data("<Templates/>".utf8),
                "Business/One.imx": m1, "ja/Study/二.imx": m2,
            ]))
        #expect(files.map(\.title) == ["One", "二"])
        #expect(files.map(\.category) == ["Business", "Study"])
        #expect(try IMXReader.read(files[1].data).map.metadata["model"] == "6.0.0")
        #expect(throws: MapError.invalidFile) { try IMXReader.collection(m1) }
    }

    @Test func malformed() throws {
        for name in ["/absolute", "a/../b", "a//b", "./x", "C:/x", "a\\b", ""] {
            #expect(throws: MapError.invalidFile) { try MapArchive.pack([name: Data()]) }
        }
        #expect(throws: MapError.invalidFile) { try IMXReader.read(Data([0, 1])) }
        #expect(throws: MapError.invalidFile) { try IMXReader.read(MapArchive.pack(["readme": Data()])) }
        #expect(throws: MapError.unsupportedVersion) {
            try IMXReader.read(MapArchive.pack([".protected": Data([1])]))
        }
        #expect(throws: MapError.limitExceeded) { try MapArchive.unpack(MapArchive.pack(fixture()), limit: 32) }
        let cases = [
            "", "<wrong/>", "<!DOCTYPE x><root/>", "<bad>", graph.replacingOccurrences(of: "312.5", with: "nan"),
            graph.replacingOccurrences(of: "312.5", with: "no-number"),
            graph.replacingOccurrences(of: #"id="a""#, with: #"id="b""#),
            graph.replacingOccurrences(of: #"target="b""#, with: #"target="c""#),
            graph.replacingOccurrences(of: #"source="b""#, with: #"source="lost""#),
            graph.replacingOccurrences(of: #"id="55""#, with: "").replacingOccurrences(
                of: "image=55", with: "image=56missing"),
            graph.replacingOccurrences(of: #" id="b""#, with: ""),
            graph.replacingOccurrences(of: "<branchNode", with: "<future").replacingOccurrences(
                of: "</branchNode>", with: "</future>"),
        ]
        for bad in cases {
            #expect(throws: (any Error).self) { try IMXReader.read(MapArchive.pack(fixture(bad))) }
        }
    }
}
