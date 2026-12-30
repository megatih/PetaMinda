import CoreGraphics
import MindaCore
import MindaGeometry
import Testing

struct RouteTests {
    private func path(from a: Idea, to b: Idea, route: LinkRoute) -> RelationshipPath {
        var link = Connection(from: a.id, to: b.id)
        link.paint.route = route
        link.points = [CGPoint(x: 400, y: -100)]
        return RelationshipPath(link, source: a, target: b, center: .zero)
    }

    @Test func exitDirectionAndReversal() throws {
        let a = Idea(id: "a", kind: .box, title: "One")
        var b = Idea(id: "b", kind: .box, title: "Two", position: CGPoint(x: 329, y: 214))
        b.style.shape = "boxEllipse"
        let frame = BoxGeometry(b).attachment
        let oriented: [LinkRoute] = [.horizontalCurve, .verticalCurve, .horizontalElbow, .verticalElbow]
        #expect(Set(LinkRoute.allCases.map(\.title)).count == LinkRoute.allCases.count)
        for (i, route) in oriented.enumerated() {
            let travel = path(from: a, to: b, route: route)
            let points = travel.curve.points
            let horizontal = i.isMultiple(of: 2)
            let end = try #require(points.last)
            if horizontal {
                #expect(points[0] == CGPoint(x: 75, y: 0))
                #expect(end == CGPoint(x: frame.minX, y: b.position.y))
            } else {
                #expect(points[0] == CGPoint(x: 0, y: a.size.height / 2))
                #expect(end == CGPoint(x: b.position.x, y: frame.minY))
            }
            let near = travel.curve.at(0).tangent
            #expect(abs(horizontal ? near.y : near.x) < 0.08)
            #expect((i < 2) == (points.count > 4))
            let reverse = path(from: b, to: a, route: route)
            for d in stride(from: 0, through: 1, by: 0.05) {
                #expect(travel.curve.at(d).position.distance(to: reverse.curve.at(1 - d).position) < 0.001)
            }
            for p in points.dropFirst().dropLast() {
                #expect(!frame.insetBy(dx: 0.01, dy: 0.01).contains(p))
                #expect(!BoxGeometry(a).attachment.insetBy(dx: 0.01, dy: 0.01).contains(p))
            }
        }
    }

    @Test func passBesideAlignedBoxes() {
        let a = Idea(id: "a", kind: .box, title: "Start")
        var b = Idea(id: "b", kind: .box, title: "Finish", position: CGPoint(x: 0, y: 146))
        b.size.width += 34
        for choice in [LinkRoute.horizontalCurve, .horizontalElbow] {
            let travel = path(from: a, to: b, route: choice)
            #expect(travel.curve.at(0.5).position.x > BoxGeometry(b).attachment.maxX + 12)
            #expect(travel.anchors.first?.x == BoxGeometry(a).attachment.maxX)
            #expect(travel.anchors.last?.x == BoxGeometry(b).attachment.maxX)
        }
        b.position = CGPoint(x: 315, y: 0)
        let other = path(from: a, to: b, route: .verticalElbow)
        #expect(other.curve.at(0.5).position.y > BoxGeometry(b).attachment.maxY + 12)
        for choice in [LinkRoute.verticalCurve, .horizontalElbow] {
            let path = path(from: a, to: a, route: choice)
            #expect(path.curve.length == 0)
        }
    }
}
