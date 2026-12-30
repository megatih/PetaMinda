import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing

@testable import MindaRender

struct RepaintTests {
    private func check(_ map: MindMap, _ prior: MapScene?, resources: [String: Data] = [:]) throws -> MapScene {
        let file = MapFile(map: map, resources: resources)
        let reference = try MapScene(file)
        let updated = try MapScene(file, reusing: prior)
        #expect(updated.map == map)
        #expect(updated.bounds == reference.bounds)
        #expect(updated.previewBounds == reference.previewBounds)
        #expect(updated.regions == reference.regions)
        #expect(updated.lowerItem == reference.lowerItem)
        #expect(updated.upperItem == reference.upperItem)
        #expect(updated.labelBounds == reference.labelBounds)
        #expect(updated.badgeBounds == reference.badgeBounds)
        #expect(updated.unresolvedImages == reference.unresolvedImages)
        #expect(updated.unresolvedMarkers == reference.unresolvedMarkers)
        #expect(updated.layers.count == reference.layers.count)
        let size = CGSize(width: 800, height: 410)
        let output = try updated.png(size: size)
        #expect(try reference.png(size: size) == output)
        for rect in updated.regions.values {
            #expect(updated.hit(rect.center) == reference.hit(rect.center))
        }
        return updated
    }

    private func path(_ scene: MapScene, _ id: IdeaID) throws -> CGPath {
        for layer in scene.layers where layer.title && layer.owners == [id] {
            if case .shape(let path, _, _, _) = layer.geometry { return path.value }
        }
        throw MapError.missingIdea
    }

    @Test func dependencies() throws {
        var map = MindMap(title: "Crop plan", id: "r")
        let a = try map.add(to: "r", title: "Orchard")
        let b = try map.add(to: "r", kind: .box, title: "土")
        let c = try map.add(to: a, title: "Apricots")
        let d = try map.add(to: a, title: "Pears")
        map.connections = [Connection(from: b, to: c)]
        try map.modify(d) { $0.attributes["displayOrder"] = "true" }
        var previous = try check(map, nil)
        let stable = try path(previous, b)
        try map.modify(c) {
            $0.title = "Plums"; $0.style.underline = true
        }
        previous = try check(map, previous)
        let retained = try path(previous, b)
        #expect(stable === retained)
        try map.modify(c) { $0.order = 8 }
        previous = try check(map, previous)
        try map.modify(a) {
            $0.position.x += 50; $0.position.y -= 20
        }
        previous = try check(map, previous)
        try map.modify(a) { $0.collapsed = true }
        previous = try check(map, previous)
        try map.modify(a) { $0.collapsed = false }
        previous = try check(map, previous)
        let e = try map.add(to: d, title: "First year")
        previous = try check(map, previous)
        try map.remove([e])
        previous = try check(map, previous)
        map.theme.shadows.toggle()
        map.theme.organic = 6
        previous = try check(map, previous)
        try map.modify(c) {
            $0.style.fontSize = 23; $0.guides = [CGPoint(x: 234, y: -168)]
        }
        previous = try check(map, previous)
        map.metadata["model"] = "5.1.0"
        previous = try check(map, previous)
        map.id = UUID()
        let copy = try check(map, previous)
        let p = try path(previous, b)
        let q = try path(copy, b)
        #expect(p !== q)
        try map.modify(a) { $0.parent = c }
        #expect(throws: MapError.self) { try MapScene(MapFile(map: map), reusing: previous) }
    }

    @Test func uncachedAssets() throws {
        var map = MindMap(title: "Region", id: "r")
        let child = try map.add(to: "r", title: "Central")
        let red = try MapScene(MapFile(map: MindMap(title: "June"))).png(size: CGSize(width: 128, height: 96))
        let green = try MapScene(MapFile(map: MindMap(title: "July"))).png(size: CGSize(width: 128, height: 96))
        let key = "figure.png"
        try map.modify("r") { $0.imageKey = key }
        try map.modify(child) { $0.icons = ["unknown-marker"] }
        let before = try check(map, nil)
        let after = try check(map, before, resources: [key: red])
        _ = try check(map, after, resources: [key: green])
    }
}
