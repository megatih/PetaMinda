import CoreGraphics
import MindaCore
import MindaGeometry
import Testing

struct RelationshipTests {
    @Test func arcsAvoidCentralIdea() {
        var link = Connection(from: "start", to: "next")
        link.relative = true
        let a = CGPoint(x: -50, y: 0), b = CGPoint(x: 50, y: 0)
        let above = RelationshipPath(link, from: a, to: b, center: CGPoint(x: 0, y: 200))
        #expect(above.anchors.count == 5)
        #expect(abs(above.curve.at(0.5).position.y + 20) < 0.1)
        let below = RelationshipPath(link, from: a, to: b, center: CGPoint(x: 0, y: -100))
        #expect(below.anchors[2].y == 20)
        let short = RelationshipPath(link, from: a, to: a, center: b)
        #expect(short.curve.length < 0.001)
        link.points = [CGPoint(x: 1.2, y: -64)]
        let custom = RelationshipPath(link, from: a, to: b, center: b)
        #expect(custom.anchors == [a, CGPoint(x: 70, y: -64), b])
        link.relative = false
        let raw = RelationshipPath(link, from: a, to: b, center: b)
        #expect(raw.anchors[1] == link.points[0])
        link.points = []
        let straight = RelationshipPath(link, from: a, to: b, center: b)
        #expect(straight.anchors == [a, b])
    }
}
