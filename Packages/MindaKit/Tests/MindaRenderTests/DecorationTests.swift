import CoreGraphics
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct DecorationTests {
    @Test func cloudExtents() throws {
        var cloud = Idea(title: "Skies")
        cloud.style.shape = "boxCloud"
        for size in [
            CGSize(width: 173, height: 48), CGSize(width: 10, height: 6), CGSize(width: 355, height: 160),
        ] {
            cloud.size = size
            let box = BoxGeometry(cloud)
            let path = BoxDrawing.path(for: cloud, box: box)
            let envelope = box.envelope.insetBy(dx: -0.01, dy: -0.01)
            #expect(envelope.contains(path.boundingBoxOfPath))
            #expect(path.contains(.zero))
            #expect(path.contains(CGPoint(x: box.content.maxX, y: box.content.minY)))
            #expect(path.boundingBoxOfPath.width >= size.width + 29)
            #expect(path.boundingBoxOfPath.height >= size.height + 33)
        }
    }

    @Test func plainCenterArtCaption() throws {
        var map = MindMap(title: "Travel Routes", id: "map")
        try map.modify("map") { idea in
            idea.size = CGSize(width: 182, height: 83)
            idea.imageKey = "art"
        }
        let native = try #require(MapScene(MapFile(map: map)).labelBounds["map"])
        map.metadata["model"] = "6.0.0"
        let wrapped = try #require(MapScene(MapFile(map: map)).labelBounds["map"])
        #expect(wrapped.height > native.height * 1.5)
        #expect(wrapped.width < 146)
        #expect(wrapped.midY < native.midY - 2)
        try map.modify("map") { $0.style.spacing = 3 }
        #expect(try MapScene(MapFile(map: map)).labelBounds["map"] == native)
        try map.modify("map") { $0.style.spacing = 0 }
        try map.modify("map") { $0.richTitle = "<p>Travel Routes</p>" }
        let rich = try #require(MapScene(MapFile(map: map)).labelBounds["map"])
        #expect(rich == native)
    }

    @Test func calloutTail() throws {
        var map = MindMap(title: "Review", id: "a")
        let id = try map.add(to: "a", kind: .box, title: "Quote", at: CGPoint(x: 350, y: 0))
        for rounded in [false, true] {
            try map.modify(id) {
                $0.style.shape = "boxCallout"; $0.style.rounded = rounded; $0.size = CGSize(width: 200, height: 60)
            }
            let idea = try #require(map.idea(id))
            let box = BoxGeometry(idea)
            let path = BoxDrawing.path(for: idea, box: box)
            #expect(path.boundingBoxOfPath.maxY == 37.5)
            #expect(path.contains(CGPoint(x: 251, y: -29)) != rounded)
            #expect(box.envelope.contains(path.boundingBoxOfPath))
            #expect(box.attachment == box.content)
            let tip = CGPoint(x: 272.5, y: 35)
            #expect(path.contains(tip))
            #expect(try MapScene(MapFile(map: map)).hit(tip, tolerance: 0) == id)
        }
    }

    @Test func pictureSampling() throws {
        let source = CGRect(x: 11.25, y: 53, width: 202.25, height: 37.8)
        let camera = Camera(scale: 0.5, offset: CGPoint(x: -3.5, y: 7))
        let aligned = MapPreview.sampleRect(source, scale: camera.scale)
        #expect(camera.view(aligned) == CGRect(x: 2.5, y: 34, width: 101, height: 18))
        #expect(MapPreview.sampleRect(.zero, scale: 0.5) == .zero)
        #expect(MapPreview.sampleRect(source, scale: 0) == source)
        #expect(MapMarker(key: "symbols.alert")?.name == "Radiation hazard")
    }

    @Test func shadowGeometry() throws {
        var map = MindMap(title: "Study", id: "a")
        map.metadata["model"] = "5.1.0"
        map.theme.widths = [25, 5, 1]
        let id = try map.add(to: "a", title: "Work", at: CGPoint(x: 400, y: 0))
        let leaf = try map.add(to: id, title: "", at: CGPoint(x: 750, y: 0))
        let branch = try #require(BranchLayout(map).branches[leaf])
        let geometry = BranchShade(branch.atScale(0.5), resolution: 0.5)
        #expect(geometry.offset == CGSize(width: 4, height: 6))
        #expect(abs(geometry.end - 5.04777) < 0.001)
        #expect(geometry.start == 5)
        map.theme.shadows = false
        let plain = try MapPreview(MapFile(map: map))
        map.theme.shadows = true
        let shadow = try MapPreview(MapFile(map: map))
        #expect(plain.scene.regions == shadow.scene.regions)
        #expect(try shadow.png() != plain.png())
        map.theme.widths = [5, 3, 3]
        let constant = try #require(BranchLayout(map).branches[leaf])
        let flat = BranchShade(constant, resolution: 1)
        #expect(flat.start == 3 && flat.end == 3)
    }

    @Test func burstExtremes() throws {
        var map = MindMap(title: "News", id: "root")
        try map.modify("root") {
            $0.style.shape = "boxExplosion"; $0.size = CGSize(width: 150, height: 50)
        }
        let idea = try #require(map.idea("root"))
        let box = BoxGeometry(idea)
        let path = BoxDrawing.path(for: idea, box: box)
        #expect(path.contains(idea.position))
        #expect(abs(path.boundingBoxOfPath.width - 260) < 0.01)
        #expect(abs(path.boundingBoxOfPath.height - 100) < 0.01)
        #expect(!path.contains(CGPoint(x: 125, y: 12)))
    }
}
