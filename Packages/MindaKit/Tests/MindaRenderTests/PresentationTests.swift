import CoreGraphics
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct PresentationTests {
    @Test func proportionalTipSpace() throws {
        var map = MindMap(title: "Plan", id: "parent")
        map.theme.widths = [5, 5, 5]
        let left = try map.add(to: "parent", title: "大阪", at: CGPoint(x: -500, y: 0))
        try map.modify(left) {
            $0.style.fontSize = 24; $0.style.alignment = "end"
        }
        map.metadata["model"] = "5.1.0"
        let old = try MapScene(MapFile(map: map))
        map.metadata["model"] = "6.0.0"
        let recent = try MapScene(MapFile(map: map))
        let olderText = try #require(old.labelBounds[left])
        let newerText = try #require(recent.labelBounds[left])
        #expect(abs(olderText.minX - newerText.minX - 17) < 0.1)
        try map.modify(left) { $0.icons = ["symbols.tick"] }
        map.metadata["model"] = "5.1.0"
        let illustrated = try MapScene(MapFile(map: map))
        let flag = try #require(illustrated.badgeBounds[left]?.first)
        #expect(flag.width == 24)
        #expect(illustrated.labelBounds[left]?.minX ?? -500 > flag.maxX)
    }

    @Test func transformedPictureMeasuresAllCorners() {
        let area = CGRect(x: 50, y: 50, width: 90, height: 90)
        var art = Picture(owner: nil, key: "photo", frame: area)
        var measure = PreviewMeasure(model: "6.0.0", scale: 0.5)
        art.rotation = 45
        measure.picture(art, in: area)
        #expect(measure.bounds.minY == 14)
        #expect(measure.bounds.maxX == 174)
        #expect(measure.upper == art.id)
        art.rotation = 0
        art.strokeWidth = 4
        measure = PreviewMeasure(model: "6.0.0", scale: 0.5)
        measure.picture(art, in: area)
        #expect(measure.bounds.minY == 32)
    }

    @Test func legacyPixelMetrics() throws {
        var map = MindMap(title: "Grow", id: "a")
        map.theme.widths = [3, 3, 3]  // Isolate glyph advances on a horizontal, untapered baseline.
        let id = try map.add(to: "a", title: "Green", at: CGPoint(x: 420, y: 0))
        let branch = try #require(BranchLayout(map).branches[id])
        let type = TypeLayout()
        var style = IdeaStyle()
        style.alignment = "end"
        style.fontFamily = "Arial"
        style.fontSize = 14
        let integer = type.branch("Supporting", style: style, path: branch, iconSpace: 0, resolution: 1)
        let natural = type.branch("Supporting", style: style, path: branch, iconSpace: 0)
        #expect(!integer.extent.isNull && !natural.extent.isNull)
        #expect(abs(integer.extent.width.rounded() - integer.extent.width) < 0.1)
        #expect(integer.extent != natural.extent)
        style.fontFamily = "Arial Unicode MS"
        let mixed = type.branch("海流の調査", style: style, path: branch, iconSpace: 0, resolution: 1)
        #expect(!mixed.path.isEmpty)
    }

    @Test func iconsFollowBaseline() throws {
        var map = MindMap(title: "Region", id: "root")
        let id = try map.add(to: "root", title: "City", at: CGPoint(x: 500, y: 0))
        try map.modify(id) { $0.icons = ["people.group", "numbers.n2"] }
        let scene = try MapScene(MapFile(map: map))
        let marks = try #require(scene.badgeBounds[id])
        #expect(marks.count == 2)
        #expect(!marks[0].intersects(marks[1]))
        #expect(marks[0].maxX < 500 && marks[1].maxX < 500)
        #expect(marks[0].maxY < -8)
        #expect(marks[1].minX > (scene.labelBounds[id]?.maxX ?? 0))
    }

    @Test func lowerHandleClearance() throws {
        var map = MindMap(title: "Schedule", id: "a")
        map.metadata["model"] = "6.0.0"
        let child = try map.add(to: "a", title: "April", at: CGPoint(x: 600, y: 200))
        let id = try map.add(to: child, title: "", at: CGPoint(x: 1150, y: 500))
        for side: CGFloat in [1000, 2000] {
            let preview = try MapPreview(MapFile(map: map), longestSide: side)
            let tip = preview.camera.view(try #require(map.idea(id)).position)
            #expect(preview.size.height == (tip.y + 8 + 12 * preview.camera.scale).rounded())
        }
        try map.modify(id) { $0.icons = ["calendarweek.mon_cal"] }
        let badge = try MapPreview(MapFile(map: map))
        let region = try #require(badge.scene.badgeBounds[id]?.first)
        #expect(badge.camera.view(region).maxY < badge.size.height)
    }

    @Test func twoPassFraming() throws {
        var map = MindMap(title: "Coast", id: "a")
        map.metadata["model"] = "6.0.0"
        let id = try map.add(to: "a", title: "Sea", at: CGPoint(x: 1800, y: 20))
        let first = try MapPreview(MapFile(map: map))
        #expect(first.camera.scale > 0.4 && first.camera.scale < 0.6)
        #expect(first.size.width.rounded(.up) == first.size.width)
        #expect(first.size.width >= 1000 && first.size.width < 1024)
        try map.modify(id) { $0.icons = ["topic.tick"] }
        let next = try MapPreview(MapFile(map: map))
        #expect(next.camera.scale < first.camera.scale)
        #expect(try MapImage.decode(next.png())?.width == Int(next.size.width))
        #expect(try MapImage.decode(next.png(surface: CGSize(width: 800, height: 700)))?.height == 700)
        map.metadata["model"] = "5.1.0"
        let older = try MapPreview(MapFile(map: map))
        #expect(older.camera.scale > next.camera.scale)
        #expect(throws: MapError.self) { try MapPreview(MapFile(map: map), longestSide: 0) }
    }

    @Test func textFitsBoxes() {
        let writer = TypeLayout()
        var style = IdeaStyle()
        style.fontSize = 24
        let area = CGRect(x: 0, y: 0, width: 138, height: 80)
        for text in ["Coastal wetlands", "沿岸湿地と生態系", "one\ntwo", "Planting for the future", "Earth 🌍"] {
            let outline = writer.box(text, style: style, rect: area)
            #expect(!outline.isEmpty)
            #expect(area.insetBy(dx: -1, dy: -1).contains(outline.boundingBoxOfPath))
        }
        let two = writer.box("Coastal wetlands", style: style, rect: area)
        #expect(two.boundingBoxOfPath.height > 35)
    }

    @Test func shapesAndLocalArt() throws {
        var map = MindMap(title: "Survey", id: "parent")
        let image = try MapScene(MapFile(map: map)).png(size: CGSize(width: 100, height: 80))
        for (i, name) in [
            "rectangle", "boxEllipse", "boxWaveRectangle", "boxCloud", "boxCallout", "boxBracket", "boxExplosion",
            "boxStar",
        ].enumerated() {
            let point = CGPoint(x: 350, y: CGFloat(i) * 140 - 490)
            let id = try map.add(to: "parent", kind: .box, title: "Part \(i)", at: point)
            try map.modify(id) {
                $0.size = CGSize(width: 180, height: 64)
                $0.style.shape = name
                $0.attributes["spacingLeft"] = "90"
                $0.style.alignment = "left"
            }
            map.pictures.append(
                Picture(id: "art\(i)", owner: id, key: "sample", frame: CGRect(x: 6, y: 6, width: 65, height: 52)))
        }
        let scene = try MapScene(MapFile(map: map, resources: ["sample": image]))
        #expect(scene.bounds.height > 1050)
        for (i, box) in map.ideas.dropFirst().enumerated() {
            let title = try #require(scene.labelBounds[box.id])
            let art = try #require(scene.pictureBounds["art\(i)"])
            #expect(!title.intersects(art))
            #expect(scene.hit(title.center) == box.id)
        }
        #expect(try !scene.png().isEmpty)
    }
}
