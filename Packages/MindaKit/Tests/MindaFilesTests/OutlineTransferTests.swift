import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct OutlineTransferTests {
    @Test func readableOutlines() throws {
        let xml = Data(
            """
            <opml version="2.0"><head><title>教室</title></head><body>
            <outline text="A &amp; B" _note="ask"><outline text="Sun" type="link" url="https://example.org?q=&amp;"/>
            <outline text="Repeat" type="rss" xmlUrl="https://example.org/rss" boxbranch="true"/></outline>
            <outline text="C" type="include" url="file:///outside.opml"/>
            </body></opml>
            """.utf8)
        let result = try OutlineReader.read(xml, pathExtension: "XML")
        let map = result.file.map
        #expect(result.format == .opml && map.ideas.map(\.title) == ["教室", "A & B", "Sun", "Repeat", "C"])
        #expect(map.ideas[1].content.note?.text == "ask")
        #expect(map.ideas[2].parent == map.ideas[1].id)
        #expect(map.ideas[2].content.links.first?.address == "https://example.org?q=&")
        #expect(
            map.ideas[3].kind == .box && map.ideas[3].content.links.first?.address == "https://example.org/rss")
        #expect(map.ideas[4].content.links.isEmpty && result.notices.contains(.unsafeLink))
        #expect(map.ideas.allSatisfy { $0.parent == nil || $0.position != .zero })
        var file = result.file
        file.map.ideas[3].title = "Space\t&\n\"text\""
        file.map.ideas[4].content.note = MapNote("Today\nreview \"this\"")
        file.map.ideas[4].content.links = [
            MapLink(name: "Reply", kind: .email, address: "one@example.org"),
            MapLink(name: "Link", kind: .web, address: "https://example.org"),
        ]
        file.map.ideas[4].collapsed = true
        let out = try OutlineWriter.opml(file)
        #expect(out.notices.contains(.outline))
        let tree = try XMLTree.read(out.data)
        #expect(tree["version"] == "2.0")
        let copy = try OutlineReader.read(out.data, pathExtension: "opml").file
        #expect(copy.map.ideas.map(\.title) == file.map.ideas.map(\.title))
        #expect(copy.map.ideas[4].content.note?.text == file.map.ideas[4].content.note?.text)
        #expect(copy.map.ideas[4].content.links.first?.address == "one@example.org")
        #expect(copy.map.ideas[4].collapsed)
        let limited = try OutlineWriter.opml(file, includeNotes: false)
        #expect(!String(decoding: limited.data, as: UTF8.self).contains("Today"))
        #expect(try NativePackage.decode(NativePackage.encode(copy)) == copy)
    }

    @Test func plain() throws {
        let plain = Data("\u{FEFF}Plan\n\tLocal\n\t  Dates\n\tTeam\n".utf8)
        let read = try OutlineReader.read(plain, pathExtension: "txt")
        #expect(read.file.map.ideas.map(\.title) == ["Plan", "Local", "Dates", "Team"])
        let back = try OutlineWriter.text(read.file)
        #expect(String(decoding: back.data, as: UTF8.self) == "Plan\n\tLocal\n\t\tDates\n\tTeam\n")
        let other = try OutlineReader.read(Data("A\nB".utf8), pathExtension: "txt", title: "Collection")
        #expect(other.file.map.title == "Collection" && other.file.map.ideas.count == 3)
        #expect(throws: MapError.invalidFile) { try OutlineReader.read(Data([0, 12]), pathExtension: "txt") }
        #expect(throws: MapError.invalidFile) { try OutlineReader.read(Data([0xff]), pathExtension: "txt") }
    }

    @Test func freeMind() throws {
        let data = Data(
            """
            <map version="1.0.1"><node ID="ID_1" TEXT="One">
            <node ID="ID_2" POSITION="left" TEXT="Two" STYLE="bubble" FOLDED="true" COLOR="#C80321">
            <edge COLOR="#224466"/><font NAME="Georgia" BOLD="true" ITALIC="true" SIZE="22"/>
            <icon BUILTIN="button_ok"/><icon BUILTIN="not-supported"/>
            <richcontent TYPE="NOTE"><html><body><p>Set <b>up</b> kit</p><p>Try<br/>again.</p></body></html></richcontent>
            <arrowlink DESTINATION="ID_4"/>
            <node TEXT="Child" LINK="https://example.org/"/>
            </node>
            <node ID="ID_4" position="right"><richcontent TYPE="NODE"><html><body>
            <p>Four <i>steps</i> total</p><script>unsafe()</script></body></html></richcontent></node>
            </node></map>
            """.utf8)
        let result = try OutlineReader.read(data, pathExtension: "mm")
        let file = result.file
        let a = file.map.ideas
        #expect(result.format == .freeMind && result.notices.contains(.icons))
        #expect(a.map(\.title) == ["One", "Two", "Child", "Four steps total"])
        #expect(a[1].position.x < 0 && a[3].position.x > 0)
        #expect(a[1].collapsed && a[2].position.x < a[1].position.x)
        #expect(a[1].kind == .box && a[1].style.ink == "#224466" && a[1].style.text == "#C80321")
        #expect(
            a[1].style.fontFamily == "Georgia" && a[1].style.fontSize == 22 && a[1].style.bold && a[1].style.italic
        )
        #expect(a[1].icons == ["symbols.tick"])
        #expect(a[1].content.note?.text == "Set up kit\nTry\nagain.")
        #expect(file.map.connections.first?.from == a[1].id && file.map.connections.first?.to == a[3].id)
        #expect(a[2].content.links.first?.kind == .web)
        #expect(try file.map.index().visible.count == 3)
    }

    @Test func invalidOutline() async throws {
        for invalid in [
            "<map/>", "<opml><body/></opml>", "<opml><body><outline/></body></opml>",
            "<!DOCTYPE map><map/>", "<map><node ID=\"1\"><node ID=\"1\"/></node></map>",
            "<map><node TEXT=\"A\"/></map><map/>", "<wrong><node/></wrong>",
        ] {
            #expect(throws: (any Error).self) { try OutlineReader.read(Data(invalid.utf8), pathExtension: "xml") }
        }
        #expect(throws: MapError.unsupportedVersion) { try OutlineReader.read(Data(), pathExtension: "dat") }
        let task = Task {
            try await Task.sleep(for: .seconds(1));
            return try OutlineReader.read(Data("a".utf8), pathExtension: "txt")
        }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
