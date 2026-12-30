import CoreGraphics
import MindaCore
import Testing
@testable import MindaGeometry

struct CurveTests {
    @Test func roundoffAtSubdivisionDoesNotMoveAnOffsetPin() {
        func path(_ x: CGFloat) -> Curve {
            Curve(points: [.zero, CGPoint(x: x, y: 0), CGPoint(x: 160, y: 120)])
        }
        let reference = path(135)
        let a = reference.onChord(0.33).offset(102)
        for coordinate: CGFloat in [CGFloat(135).nextUp, CGFloat(135).nextDown, 135.00000001, 134.99999999] {
            let rounded = path(coordinate)
            #expect(rounded.points.count == reference.points.count)
            #expect(rounded.onChord(0.33).offset(102).distance(to: a) < 0.00001)
        }
        #expect(path(135.01).points.count == reference.points.count + 1)
    }

    @Test func sampleAndNormals() {
        let line = Curve(points: [.zero, CGPoint(x: 100, y: 0)])
        #expect(line.length == 100)
        #expect(line.at(0.25).position == CGPoint(x: 25, y: 0))
        #expect(line.at(-1).position == .zero)
        #expect(line.at(2).position == CGPoint(x: 100, y: 0))
        #expect(line.at(0.5).offset(8) == CGPoint(x: 50, y: -8))
        #expect(line.distance(to: CGPoint(x: 25, y: 4)) == 4)
        #expect(line.distance(to: CGPoint(x: 103, y: 4)) == 5)
        #expect(!line.outline(start: 10, end: 2).isEmpty)
        let point = Curve(points: [.zero, .zero])
        #expect(point.at(0.2).position == .zero)
        #expect(point.distance(to: CGPoint(x: 3, y: 4)) == 5)
        #expect(Curve(points: []).points == [.zero])
        let arc = Curve(points: [.zero, CGPoint(x: 10, y: -10), CGPoint(x: 20, y: 0)])
        #expect(abs(arc.at(0.5).position.y + 10) < 0.001)
        #expect(arc.length > 28)
        #expect(arc.points.allSatisfy { $0.isMapPoint })
    }

    @Test func allProfiles() {
        for mode in 0...6 {
            for main in [true, false] {
                for end in [
                    CGPoint(x: 290, y: 110), CGPoint(x: -128, y: -50), CGPoint(x: 20, y: -219),
                    CGPoint(x: 0, y: 190), CGPoint(x: -250, y: 0), .zero,
                ] {
                    let anchors = BranchLayout.anchors(from: .zero, to: end, primary: main, profile: mode)
                    let route = Curve(points: anchors, smooth: mode != 4)
                    #expect(route.points.first == .zero)
                    #expect(route.points.last == end)
                    #expect(route.outline(start: 23, end: 1).allSatisfy { $0.isMapPoint })
                }
            }
        }
        let guide = CGPoint(x: 0.2, y: 6)
        let absolute = BranchLayout.resolve(guide, from: .zero, to: CGPoint(x: 100, y: 0))
        #expect(absolute == CGPoint(x: 20, y: 6))
        #expect(BranchLayout.resolve(guide, from: .zero, to: .zero) == .zero)
    }

    @Test func contactsWidthsAndVisibility() throws {
        var map = MindMap(title: "Plan", id: "root")
        let a = try map.add(to: "root", kind: .box, title: "A", at: CGPoint(x: 410, y: 100))
        let b = try map.add(to: a, title: "B", at: CGPoint(x: 700, y: 90))
        try map.modify(a) { $0.guides = [CGPoint(x: 0.5, y: -42)] }
        let scene = try BranchLayout(map)
        let first = try #require(scene.branches[a])
        #expect(first.curve.points.last?.x == 335)
        #expect(scene.branches[b]?.curve.points.first?.x == 485)
        #expect(first.start > first.end)
        #expect(first.visibleStart > 0)
        #expect(first.curve.length > 345)
        #expect(scene.branches[b]?.end ?? 100 < first.end)
        let picture = Picture(owner: a, key: "k", frame: CGRect(x: 1, y: 2, width: 70, height: 30))
        #expect(scene.frame(for: picture, in: map).origin == CGPoint(x: 336, y: 75))
        var relative = picture
        relative.owner = b
        relative.relative = true
        relative.frame.origin = CGPoint(x: 0.5, y: 3)
        #expect(scene.frame(for: relative, in: map).midX > 500)
        relative.owner = nil
        #expect(scene.frame(for: relative, in: map) == relative.frame)
        try map.modify(a) { $0.collapsed = true }
        #expect(try BranchLayout(map).branches[b] == nil)
    }

    @Test func zoomFromOversizedMap() {
        var camera = Camera.fitted(
            to: CGRect(x: -50, y: 0, width: 14_000, height: 340_000),
            size: CGSize(width: 1280, height: 800))
        let anchor = CGPoint(x: 315, y: 710)
        let point = camera.world(anchor)
        let start = camera.scale
        #expect(start < 0.005)
        #expect(camera.percentage != Double(0).formatted(.percent))
        camera.zoom(to: start * 1.1, around: anchor)
        #expect(abs(camera.scale - start * 1.1) < 1e-10)
        #expect(camera.view(point).distance(to: anchor) < 1e-9)
        camera.zoom(to: start * 0.5, around: anchor)
        #expect(camera.scale == start)
        let restored = camera
        camera.zoom(to: .nan, around: anchor)
        #expect(camera == restored)
        #expect(Camera().percentage == Double(1).formatted(.percent))
    }

    @Test func fitAndPan() {
        let canvas = CGSize(width: 1000, height: 600)
        let world = CGRect(x: 100, y: 100, width: 400, height: 200)
        var camera = Camera.fitted(to: world, size: canvas, padding: 100, maximumScale: 4)
        #expect(camera.scale == 2)
        #expect(camera.view(world.center) == CGPoint(x: 500, y: 300))
        let cursor = CGPoint(x: 362, y: 131)
        let fixed = camera.world(cursor)
        camera.zoom(to: 4, around: cursor)
        #expect(camera.world(cursor) == fixed)
        #expect(camera.view(world).width == 1600)
        #expect(Camera.fitted(to: .null, size: .zero).scale == 1)
    }
}
