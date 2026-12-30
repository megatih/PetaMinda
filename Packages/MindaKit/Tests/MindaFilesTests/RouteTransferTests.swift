import CoreGraphics
import MindaCore
import MindaGeometry
import Testing
@testable import MindaFiles

struct RouteTransferTests {
    @Test func sampledDirectionsAndNativePreservation() throws {
        var map = MindMap(title: "Link", id: "root")
        let a = try map.add(to: "root", title: "One", at: CGPoint(x: 310, y: 110))
        let b = try map.add(to: "root", title: "Two", at: CGPoint(x: 620, y: 315))
        let arrow = try map.connect(a, to: b)
        let bend = CGPoint(x: 0.37, y: -88)
        map.connections[0].points = [bend]
        for route in LinkRoute.allCases {
            map.connections[0].paint.route = route
            let native = try NativePackage.decode(NativePackage.encode(MapFile(map: map)))
            #expect(native.map.connections[0].paint.route == route)
            #expect(native.map.connections[0].points == [bend])
            let out = try IMXWriter.write(native)
            let link = try #require(IMXReader.read(out.data).map.connections.first)
            #expect(link.id == arrow)
            if route == .curved {
                #expect(link.points == [bend])
            } else {
                #expect(!link.points.isEmpty && link.points != [bend])
                let original = RelationshipPath(
                    map.connections[0], source: map.ideas[1], target: map.ideas[2], center: .zero)
                let transfer = RelationshipPath(
                    link, from: map.ideas[1].position, to: map.ideas[2].position, center: .zero)
                #expect(original.curve.at(0.5).position.distance(to: transfer.curve.at(0.5).position) < 3)
            }
        }
    }
}
