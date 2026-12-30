import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct AnnotationPaintingTests {
    @Test func followMembers() throws {
        var map = MindMap(title: "Deliveries", id: "root")
        let a = try map.add(to: "root", title: "South", at: CGPoint(x: 320, y: 80))
        let child = try map.add(to: a, kind: .box, title: "Depot", at: CGPoint(x: 550, y: 100))
        let id = try map.enclose([a], title: "Route")
        var shapes = Set<Data>()
        for shape in BoundaryShape.allCases {
            try map.changeBoundary(id) { $0.shape = shape }
            let scene = try MapScene(MapFile(map: map))
            let path = try #require(scene.boundaryPaths[id])
            let bounds = path.boundingBoxOfPath
            #expect(path.contains(map.idea(child)!.position))
            #expect(path.contains(map.idea(a)!.position))
            #expect(!path.contains(.zero))
            #expect(scene.hitAnnotation(at: map.idea(child)!.position) == nil)
            let badge = try #require(scene.annotationLabels[id])
            #expect(scene.hitAnnotation(at: badge.center) == .boundary(id))
            #expect(scene.bounds.contains(bounds))
            shapes.insert(try scene.png())
        }
        #expect(shapes.count == BoundaryShape.allCases.count)
        let original = try #require(MapScene(MapFile(map: map)).boundaryPaths[id])
        try map.modify(a) { $0.collapsed = true }
        let smaller = try #require(MapScene(MapFile(map: map)).boundaryPaths[id])
        #expect(smaller.boundingBoxOfPath.width < original.boundingBoxOfPath.width)
        try map.modify(a) { $0.isHidden = true }
        #expect(try MapScene(MapFile(map: map)).boundaryPaths[id] == nil)
    }

    @Test func hitStrokeAndLabels() throws {
        var map = MindMap(title: "Hubs", id: "hub")
        let x = try map.add(to: "hub", at: CGPoint(x: 300, y: 80))
        let y = try map.add(to: "hub", at: CGPoint(x: 320, y: -110))
        let arrow = try map.connect(x, to: y, title: "Supply")
        let perimeter = try map.enclose([x, y])
        try map.changeBoundary(perimeter) { $0.shape = .rounded }
        var drawings = Set<Data>()
        for marker in LinkMarker.allCases {
            try map.changeConnection(arrow) {
                $0.paint.start = marker; $0.arrowhead = marker.rawValue
            }
            let scene = try MapScene(MapFile(map: map))
            let line = try #require(scene.relationships[arrow])
            let point = line.curve.at(0.3).position
            #expect(scene.hitAnnotation(at: point) == .connection(arrow))
            let title = try #require(scene.annotationLabels[arrow])
            #expect(scene.hitAnnotation(at: title.center) == .connection(arrow))
            let frame = try #require(scene.boundaryPaths[perimeter]?.boundingBoxOfPath)
            #expect(scene.hitAnnotation(at: CGPoint(x: frame.minX, y: frame.midY)) == .boundary(perimeter))
            drawings.insert(try scene.png())
        }
        #expect(drawings.count == LinkMarker.allCases.count)
        var variants = Set<Data>()
        for pattern in LinePattern.allCases {
            try map.changeConnection(arrow) { $0.paint.pattern = pattern }
            variants.insert(try MapScene(MapFile(map: map)).png())
        }
        #expect(variants.count == LinePattern.allCases.count)
        try map.modify(x) { $0.isHidden = true }
        #expect(try MapScene(MapFile(map: map)).relationships[arrow] == nil)
    }

    @Test func branchCaptionDisplacement() throws {
        var map = MindMap(title: "Forests", id: "root")
        let x = try map.add(to: "root", title: "Timber", at: CGPoint(x: 400, y: 0))
        let before = try #require(MapScene(MapFile(map: map)).labelBounds[x])
        try map.modify(x) { $0.labelOffset = CGPoint(x: 10, y: -54) }
        let after = try #require(MapScene(MapFile(map: map)).labelBounds[x])
        #expect(abs(before.minX + 10 - after.minX) < 0.001)
        #expect(abs(before.minY - 54 - after.minY) < 0.001)
    }
}
