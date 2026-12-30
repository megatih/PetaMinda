import Foundation
import CoreGraphics
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct PictureEditingTests {
    @Test func pictureAndBackdrop() throws {
        var file = MapFile(map: MindMap(id: "a"))
        let b = try file.map.add(to: "a", title: "Routes", at: CGPoint(x: 375, y: -94))
        let art = try #require(MapMarker.tree.image(side: 120))
        let data = try MapImage.encode(art)
        let size = CGSize(width: 120, height: 100)
        let id = try #require(try file.insertPicture(data, size: size, placement: .attached(b)))
        let original = try MapScene(file)
        try file.map.modifyPicture(id) {
            $0.rotation = 37
            $0.followsBranch = true
            $0.caption = "Forest"
        }
        let scene = try MapScene(file)
        let area = try #require(scene.pictureBounds[id])
        #expect(scene.picture(at: area.center) == id)
        #expect(scene.picture(at: area.origin) == nil)
        #expect(scene.picture(at: CGPoint(x: 5000, y: 2000)) == nil)
        #expect(scene.pictureCaptions[id] != nil)
        #expect(try original.png() != scene.png())
        #expect(scene.bounds.maxY >= scene.pictureCaptions[id]!.maxY)
        try file.insertPicture(data, size: size, placement: .background)
        var versions = Set<Data>()
        for mode in MapBackdrop.SizeMode.allCases {
            file.map.backdrop?.mode = mode
            versions.insert(try MapScene(file).png(size: CGSize(width: 500, height: 250)))
        }
        #expect(versions.count == MapBackdrop.SizeMode.allCases.count)
        file.map.backdrop?.opacity = 0
        #expect(try MapScene(file).png() == scene.png())
    }

    @Test func customBadges() throws {
        var file = MapFile(map: MindMap(title: "Trips", id: "a"))
        let id = try file.map.add(to: "a", title: "Routes", at: CGPoint(x: 390, y: 0))
        let bytes = try MapImage.encode(try #require(MapMarker.tree.image(side: 64)))
        #expect(MapMarker.tree.image(side: 0) == nil)
        try file.insertPicture(bytes, size: CGSize(width: 64, height: 64), placement: .icons([id, "a"]))
        try file.map.toggleIcon("emoji:🌿", on: [id, "a"])
        try file.map.modify(id) { $0.iconSize = 45 }
        let scene = try MapScene(file)
        #expect(scene.badgeBounds["a"]?.count == 2)
        #expect(scene.badgeBounds[id]?.last?.width == 45)
        #expect(scene.unresolvedImages.isEmpty && scene.unresolvedMarkers.isEmpty)
        let png = try scene.png()
        try file.map.toggleIcon("emoji:🌿", on: [id, "a"])
        #expect(try MapScene(file).png() != png)
        #expect(MapImage.emoji("🌿") != nil)
        #expect(MapImage.emoji("") == nil)
    }
}
