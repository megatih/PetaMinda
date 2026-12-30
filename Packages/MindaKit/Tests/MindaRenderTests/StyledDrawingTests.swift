import CoreGraphics
import Foundation
import MindaCore
import Testing
@testable import MindaRender

struct StyledDrawingTests {
    @Test func mixedWeightAndColor() throws {
        var map = MindMap(title: "Green\nPaths", id: "hub")
        var first = IdeaStyle()
        first.bold = true
        first.text = "#008800"
        first.fontSize = 21
        var second = first
        second.text = "#B42176"
        second.italic = true
        second.underline = true
        let fragments = [LabelRun("Green\n", style: first), LabelRun("Paths", style: second)]
        let frame = CGRect(x: 0, y: 0, width: 110, height: 90)
        let writer = TypeLayout()
        let paint = writer.styledBox(fragments, style: first, rect: frame)
        #expect(Set(paint.keys) == [first.text, second.text])
        let top = try #require(paint[first.text]?.boundingBoxOfPath)
        let bottom = try #require(paint[second.text]?.boundingBoxOfPath)
        #expect(top.maxY < bottom.minY)
        #expect(frame.contains(top.union(bottom)))
        let plain = try MapScene(MapFile(map: map)).png()
        map.ideas[0].labelRuns = fragments
        #expect(try MapScene(MapFile(map: map)).png() != plain)
    }
}
