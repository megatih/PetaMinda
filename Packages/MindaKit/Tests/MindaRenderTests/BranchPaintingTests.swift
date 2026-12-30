import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct BranchPaintingTests {
    @Test func renderEveryStyle() throws {
        var map = MindMap(title: "Crossing", id: "r")
        var east = Idea(id: "a", parent: "r", title: "Curved", position: CGPoint(x: 384, y: 105))
        east.guides = [CGPoint(x: 140, y: 0), CGPoint(x: 248, y: 117)]
        var west = Idea(id: "b", parent: "r", kind: .box, title: "West", position: CGPoint(x: -319, y: -46))
        west.size = CGSize(width: 108, height: 44)
        map.ideas += [east, west]
        let plain = try MapScene(MapFile(map: map))
        var pngs = Set<Data>(), vectors = Set<Data>()
        for finish in BranchFinish.allCases {
            map.ideas[1].branchFinish = finish
            map.ideas[2].branchFinish = finish
            let file = MapFile(map: map)
            let scene = try MapScene(file)
            #expect(scene.labelBounds == plain.labelBounds)
            let png = try scene.png()
            #expect(pngs.insert(png).inserted)
            #expect(try MapScene(file).png() == png)
            let art = try Artwork(file)
            let svg = try art.svg(ArtworkSize())
            #expect(vectors.insert(svg.data).inserted)
            #expect(svg.images.isEmpty)
            let page = try #require(CGDataProvider(data: art.pdf(ArtworkSize()) as CFData))
            #expect(CGPDFDocument(page)?.numberOfPages == 1)
            let branch = try #require(scene.layout.branches["a"])
            #expect(scene.hit(branch.curve.at(0.73).position) == "a")
        }
    }

    @Test func veryShortAndVeryLongStrokes() throws {
        for distance in [0, 1, 20, 990_000] {
            let line = Curve(points: [.zero, CGPoint(x: distance, y: 0)], smooth: false)
            for finish in BranchFinish.allCases where finish != .plain {
                let path = BranchPainting(curve: line, start: 12, end: 0, visibleStart: 0)
                let marks = path.paint(finish, ink: .mapColor("#1258B3"))
                #expect(marks.count < 16)
                let frame = marks.reduce(CGRect.null) { $0.union($1.bounds) }
                #expect(!frame.isNull && frame.minX >= -24 && frame.maxX <= CGFloat(distance + 24))
                #expect(frame.minY > -24 && frame.maxY < 24)
            }
        }
    }
}
