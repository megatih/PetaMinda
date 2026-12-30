import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct RichLabelTests {
    @Test func unclosedSpans() throws {
        let raw =
            #"<html><body><span><b><p><span style="color: #123456;font-size: 25pt"><b>City &amp; coast</b></p><p><span style="color:#ac4717"><i>Walks</i></p></body></html>"#
        var map = MindMap(title: "City & coast  Walks", id: "c")
        IMXStyle.applyRichLabel(raw, to: &map.ideas[0])
        let idea = map.ideas[0]
        #expect(idea.title == "City & coast\nWalks")
        let runs = try #require(idea.styledTitle)
        #expect(runs.map(\.text).joined() == idea.title)
        #expect(runs[0].size == 25 && runs[0].bold && runs[0].color == "#123456")
        #expect(runs.last?.color == "#ac4717" && runs.last?.italic == true)
        #expect(try NativePackage.decode(NativePackage.encode(MapFile(map: map))).map == map)
        try map.modify("c") { $0.title = "Updated" }
        #expect(map.ideas[0].styledTitle == nil)
    }

    @Test func externalAndMalformedMarkup() {
        var idea = Idea(id: "one", parent: nil, kind: .central, title: "Safe")
        for source in [
            "<p><span>Wrong", "<!DOCTYPE foo><span>Unsafe", "<span style='color:red'>",
            "<span>Safe<script>text</script></span>", "<span>Safe<bad", String(repeating: "<span>", count: 25000),
        ] {
            IMXStyle.applyRichLabel(source, to: &idea)
            #expect(idea.styledTitle == nil && idea.title == "Safe")
        }
        IMXStyle.applyRichLabel(
            "<p><span style='font-style:italic;font-weight:bold;text-decoration:underline'>Sa&#102;e</span></p>",
            to: &idea)
        #expect(idea.style.bold && idea.style.italic && idea.style.underline)
    }

    @Test func adjacentWeights() throws {
        var idea = Idea(id: "a", parent: nil, kind: .central, title: "Open maps")
        IMXStyle.applyRichLabel(
            "<span style='font-size:36pt'><b>O</b></span><span style='font-size:18pt'>pen maps</span>", to: &idea)
        let runs = try #require(idea.styledTitle)
        #expect(runs.count == 2 && runs[0].size == 36 && runs[1].size == 18)
    }
}
