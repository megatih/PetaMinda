import CoreGraphics
import Foundation
import MindaCore
import Testing
@testable import MindaRender

struct SketchRenderingTests {
    @Test func marksAndSelection() throws {
        var sketch = Sketch()
        sketch.size = CGSize(width: 200, height: 140)
        let points = [CGPoint(x: 18, y: 25), CGPoint(x: 180, y: 100)]
        let plain = try SketchArtist.png(sketch, scale: 1)
        var versions = Set<Data>()
        for tool in SketchTool.allCases where tool != .select && tool != .eraser {
            var mark = SketchMark(tool, points: points)
            mark.paint.fill = "#2097AC"
            if [.polygon, .pencil, .brush, .spray].contains(tool) {
                mark.points.insert(CGPoint(x: 90, y: 39), at: 1)
            }
            if tool == .text { mark.text = "Talk"; mark.paint.italic = true; mark.paint.bold = true }
            if tool == .image { mark.image = try MapImage.encode(try #require(MapMarker.alarm.image(side: 64))) }
            sketch.marks = [mark]
            let png = try SketchArtist.png(sketch, scale: 1)
            #expect(png != plain, "\(tool)")
            #expect(try SketchArtist.png(Sketch.read(sketch.encoded()), scale: 1) == png)
            versions.insert(png)
            let bounds = SketchArtist.bounds(mark)
            #expect(!bounds.isNull)
            let test =
                [.pencil, .brush, .polygon, .spray, .line].contains(tool) ? points[0] : CGPoint(x: 95, y: 62)
            #expect(SketchArtist.pick(in: sketch, at: test) == mark.id, "\(tool)")
            #expect(SketchArtist.pick(in: sketch, at: CGPoint(x: 300, y: 280)) == nil)
        }
        #expect(versions.count == SketchTool.allCases.count - 2)
    }

    @Test func eraserAndMaximums() throws {
        var sketch = Sketch()
        sketch.paper = "#F7FAFA"
        let original = try SketchArtist.png(sketch, scale: 1)
        let dot = SketchMark(.pencil, points: [CGPoint(x: 200, y: 120)])
        sketch.marks = [dot]
        #expect(try SketchArtist.png(sketch, scale: 1) != original)
        var wipe = SketchMark(.eraser, points: dot.points)
        wipe.paint.width = 40
        sketch.marks.append(wipe)
        #expect(try SketchArtist.png(sketch, scale: 1) == original)
        #expect(throws: MapError.limitExceeded) { try SketchArtist.png(sketch, scale: 1000) }
        #expect(SketchArtist.bounds(SketchMark(.line, points: [])).isNull)
        var bad = SketchMark(.image, points: [.zero, CGPoint(x: 40, y: 40)])
        bad.image = Data([1, 2, 3])
        sketch.marks = [bad]
        #expect(throws: MapError.invalidFile) { try SketchArtist.png(sketch) }
    }
}
