import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct RichCurveTests {
    @Test func measureRichTitle() throws {
        var map = try sample(1)
        let initial = try #require(MapScene.measuredLabels(map)["a"])
        try map.modify("a") { idea in
            idea.labelRuns?[1].size = 74
            idea.attributes["labelSuffix"] = " hours"
        }
        let big = try #require(MapScene.measuredLabels(map)["a"])
        #expect(big.width > initial.width + 100 && big.height > initial.height * 2)
        try map.modify("a") { idea in
            idea.attributes["caseOverride"] = "true"
            idea.style.variant = "lower_case"
            idea.attributes["labelSuffix"] = nil
        }
        let small = try #require(MapScene.measuredLabels(map)["a"])
        #expect(small.width < big.width && small.height == big.height)
        try map.arrange(from: ["r"], measuring: MapScene.measuredLabels(map), condensing: true)
        #expect(try MapScene(MapFile(map: map)).labelBounds["a"]!.width > 130)
    }

    private func sample(_ sign: Int) throws -> MindMap {
        var map = MindMap(title: "Type", id: "r")
        var item = Idea(id: "a", parent: "r", title: "Walk 東京 café", position: CGPoint(x: sign * 445, y: 95))
        item.guides = [CGPoint(x: 190 * sign, y: 0), CGPoint(x: 260 * sign, y: 92)]
        var contrast = item.style
        contrast.fontFamily = "Hiragino Sans"
        contrast.text = "#A9303B"
        contrast.underline = true
        contrast.fontSize = 24
        var second = item.style
        second.fontFamily = "Georgia"
        second.italic = true
        second.text = "#006B3F"
        item.labelRuns = [
            LabelRun("Walk ", style: item.style), LabelRun("東京", style: contrast),
            LabelRun(" café", style: second),
        ]
        map.ideas.append(item)
        return map
    }

    @Test func mixedOnBothSides() throws {
        for sign in [-1, 1] {
            var map = try sample(sign)
            let mixed = try MapScene(MapFile(map: map))
            let area = try #require(mixed.labelBounds["a"])
            let art = try Artwork(MapFile(map: map))
            let svg = try art.svg(ArtworkSize())
            let source = String(decoding: svg.data, as: UTF8.self)
            #expect(source.contains("#A9303B") && source.contains("#006B3F"))
            let page = try #require(CGDataProvider(data: art.pdf(ArtworkSize()) as CFData))
            #expect(CGPDFDocument(page)?.numberOfPages == 1)
            let delta = CGPoint(x: 13, y: -22)
            map.ideas[1].labelOffset = delta
            let shifted = try MapScene(MapFile(map: map))
            let moved = try #require(shifted.labelBounds["a"])
            #expect(abs(moved.minX - area.minX - 13) < 0.0001)
            #expect(abs(moved.minY - area.minY + 22) < 0.0001)
            #expect(shifted.hit(moved.center) == "a")
            map.ideas[1].labelOffset = nil
            map.ideas[1].labelRuns = nil
            let plain = try MapScene(MapFile(map: map))
            #expect(try plain.png() != mixed.png())
            #expect(area.height > 10 && area.width < 240)
        }
    }

    @Test func markerRoomAndCase() throws {
        var map = try sample(1)
        map.ideas[1].icons = ["plus"]
        map.ideas[1].attributes["displayOrder"] = "true"
        map.ideas[1].attributes["labelSuffix"] = " "
        map.ideas[1].style.alignment = "end"
        let scene = try MapScene(MapFile(map: map))
        let area = try #require(scene.labelBounds["a"])
        let badge = try #require(scene.badgeBounds["a"]?.first)
        #expect(badge.minX >= area.maxX - 1)
        map.ideas[1].attributes["caseOverride"] = "true"
        map.ideas[1].style.variant = "upper_case"
        let upper = try MapScene(MapFile(map: map))
        #expect(try scene.png() != upper.png())
    }
}
