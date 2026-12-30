import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing

struct PicturePlacementTests {
    @Test func changeParentsWithoutDrift() throws {
        var file = MapFile(map: MindMap(id: "r"))
        let b = try file.map.add(to: "r", title: "Tide", at: CGPoint(x: 300, y: -100))
        for placement: PicturePlacement in [.attached(b), .attached("r"), .floating(CGPoint(x: 270, y: 20))] {
            let id = try #require(
                try file.insertPicture(Data([1]), size: CGSize(width: 64, height: 52), placement: placement))
            let layout = try BranchLayout(file.map)
            let initial = try #require(file.map.picture(id))
            let rect = layout.frame(for: initial, in: file.map)
            try file.map.modifyPicture(id) { p in
                p.resize(to: CGSize(width: 120, height: 70))
                p.move(by: CGSize(width: 23, height: -5))
            }
            let moved = layout.frame(for: try #require(file.map.picture(id)), in: file.map)
            #expect(abs(moved.midX - rect.midX - 23) < 0.001 && abs(moved.midY - rect.midY + 5) < 0.001)
            try file.map.attachPicture(id, to: nil)
            #expect(file.map.picture(id)?.frame == moved)
            try file.map.attachPicture(id, to: "r")
            #expect(layout.frame(for: try #require(file.map.picture(id)), in: file.map) == moved)
            try file.map.attachPicture(id, to: b)
            let p = try #require(file.map.picture(id))
            #expect(p.relative)
            #expect(layout.frame(for: p, in: file.map).center.distance(to: moved.center) < 0.001)
            #expect(throws: MapError.missingIdea) { try file.map.attachPicture(id, to: "?") }
        }
    }
}
