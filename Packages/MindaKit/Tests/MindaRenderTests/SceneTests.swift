import CoreGraphics
import Foundation
import ImageIO
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct SceneTests {
    @Test func renderingAndPicking() throws {
        var map = MindMap(title: "Relationships", id: "root")
        let a = try map.add(to: "root", title: "言語")
        let b = try map.add(to: "root", kind: .box, title: "Plan")
        let tip = try map.add(to: b, title: "Next step")
        try map.modify(a) { $0.icons = ["checkmark"] }
        map.connections = [Connection(from: a, to: tip)]
        let scene = try MapScene(MapFile(map: map))
        #expect(scene.bounds.width > 670)
        #expect(scene.hit(.zero) == "root")
        #expect(scene.hit(try #require(map.idea(a)).position) == a)
        #expect(scene.hit(try #require(map.idea(b)).position) == b)
        #expect(scene.hit(CGPoint(x: -40_000, y: -60_000)) == nil)
        #expect(scene.regions.count == map.ideas.count)
        #expect(scene.labelBounds[a]?.width ?? 0 > 0)
        let image = try scene.png(size: CGSize(width: 880, height: 540))
        let source = try #require(CGImageSourceCreateWithData(image as CFData, nil))
        let raster = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(raster.width == 880 && raster.height == 540)
        map.metadata["author"] = "Test"
        #expect(try MapScene(MapFile(map: map)).png(size: CGSize(width: 880, height: 540)) == image)
        try map.modify(b) { $0.collapsed = true }
        let collapsed = try MapScene(MapFile(map: map))
        #expect(collapsed.regions[tip] == nil)
        #expect(throws: MapError.limitExceeded) { try scene.png(size: .zero) }
    }

    @Test func layeredPicturesAndTypography() throws {
        var map = MindMap(title: "Study", id: "a")
        let image = try MapScene(MapFile(map: map)).png(size: CGSize(width: 200, height: 100))
        map.ideas[0].imageKey = "example"
        map.theme.shadows = true
        map.pictures = [
            Picture(id: "p", owner: nil, key: "example", frame: CGRect(x: 500, y: 100, width: 120, height: 60))
        ]
        map.pictures[0].rotation = 45
        for i in 0...6 {
            let child = try map.add(
                to: "a", title: ["abc", "café", "開発", "Overview", "مستقبل", "Hello", "Fit"][i])
            try map.modify(child) { idea in
                idea.style.alignment =
                    ["start", "center", "end", "labelSpaced", "alignLabelMiddle", "alignLabelEnd", "fit"][i]
                idea.style.italic = i == 4
                idea.style.underline = i == 3
                idea.icons = ["common.flag"]
            }
        }
        let scene = try MapScene(MapFile(map: map, resources: ["example": image]))
        #expect(scene.pictureBounds["p"]?.height ?? 0 > 60)
        #expect(scene.bounds.maxX > 580)
        #expect(try scene.png().count > 1000)
        #expect(scene.labelBounds.count == 8)
    }
}
