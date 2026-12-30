import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct ColorGlyphTests {
    @Test func coincidentIdeaStillHasALabel() throws {
        var map = MindMap(title: "Location", id: "r")
        map.ideas.append(Idea(id: "a", parent: "r", title: "駅の計画 · القاهرة · e\u{301}"))
        let original = try MapScene(MapFile(map: map))
        let a = try #require(original.labelBounds["a"])
        #expect(a.width > 40 && a.height > 5)
        #expect(original.hit(a.center) == "a")
        #expect(original.map.ideas[1].position == .zero)
        map.ideas[1].position = CGPoint(x: 300, y: 200)
        let moved = try MapScene(MapFile(map: map), reusing: original)
        #expect(moved.labelBounds["a"] != a)
        let back = try MapScene(MapFile(map: original.map), reusing: moved)
        #expect(back.labelBounds["a"] == a)
    }

    @Test func colorOnlyLabels() throws {
        var map = MindMap(title: "🌍", id: "r")
        map.ideas += [
            Idea(id: "a", parent: "r", title: "🧑🏽‍🔬", position: CGPoint(x: 343, y: 111)),
            Idea(id: "b", parent: "r", kind: .box, title: "🎨", position: CGPoint(x: -321, y: -117)),
        ]
        let file = MapFile(map: map)
        let scene = try MapScene(file)
        for id in ["r", "a", "b"] {
            let bounds = try #require(scene.labelBounds[id])
            #expect(bounds.height > 5 && bounds.width > 5)
            #expect(scene.regions[id]?.contains(bounds) == true)
            #expect(scene.hit(bounds.center) == id)
        }
        #expect(file.resources.isEmpty && scene.map == map)
        let before = try #require(scene.labelBounds["a"])
        map.ideas[1].labelOffset = CGPoint(x: 13, y: -14)
        let moved = try MapScene(MapFile(map: map), reusing: scene)
        let after = try #require(moved.labelBounds["a"])
        #expect(abs(after.midX - before.midX - 13) < 0.001 && abs(after.midY - before.midY + 14) < 0.001)
        #expect(
            try moved.png(size: CGSize(width: 950, height: 630))
                != scene.png(size: CGSize(width: 950, height: 630)))
        let art = try Artwork(file)
        let svg = try art.svg(ArtworkSize(), embed: false)
        #expect(svg.images.count == 3)
        for bytes in svg.images.values {
            let image = try #require(MapImage.decode(bytes))
            try checkColor(image)
        }
        let pdf = try art.pdf(ArtworkSize())
        #expect(!pdf.isEmpty)
    }

    private func checkColor(_ image: CGImage) throws {
        let width = 60
        var data = [UInt8](repeating: 0, count: width * width * 4)
        try data.withUnsafeMutableBytes { buffer in
            let context = try #require(
                CGContext(
                    data: buffer.baseAddress, width: width, height: width,
                    bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: width))
        }
        var colored = 0
        for i in stride(from: 0, to: data.count, by: 4) {
            let red = Int(data[i])
            let green = Int(data[i + 1])
            let blue = Int(data[i + 2])
            if abs(red - green) + abs(green - blue) > 35 { colored += 1 }
        }
        #expect(colored > 90)
    }

    @Test func alternateAndRichLabels() throws {
        var map = MindMap(title: "Trees", id: "r")
        map.ideas.append(Idea(id: "a", parent: "r", title: "🪴", position: CGPoint(x: -340, y: 120)))
        let file = MapFile(map: map)
        for mode in DiagramKind.allCases {
            let diagram = try DiagramScene(file, kind: mode)
            #expect(diagram.labels["a"]?.width ?? 0 > 5)
        }
        let space = try SpaceLayout(file.map)
        let node = try #require(space.nodes.first { $0.key == "a" })
        let title = SpaceTitles(file).title(node)
        #expect(title.colors.count == 1)
        if case .picture(let glyph, let bounds, _) = title.colors.first {
            #expect(bounds.width > 5)
            try checkColor(glyph)
        } else {
            Issue.record("The 3D title lost its color glyph")
        }
        for kind in [IdeaKind.branch, .box] {
            map.ideas[1] = Idea(
                id: "a", parent: "r", kind: kind, title: "Trees 🪴", position: CGPoint(x: -340, y: 120))
            var style = map.ideas[1].style
            style.underline = true
            map.ideas[1].labelRuns = [LabelRun("Trees ", style: style), LabelRun("🪴", style: style)]
            let art = try Artwork(MapFile(map: map))
            #expect(try art.svg(ArtworkSize(), embed: false).images.count == 1)
        }
        let empty = MapFile(map: MindMap(title: "  ", id: "x"))
        #expect(try MapScene(empty).labelBounds["x"] == nil)
    }
}
