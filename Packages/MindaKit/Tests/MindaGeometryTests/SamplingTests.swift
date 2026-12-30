import CoreGraphics
import MindaGeometry
import Testing

struct SamplingTests {
    @Test func straightAndReversed() {
        let control = [CGPoint.zero, CGPoint(x: 120, y: 0), CGPoint(x: 310, y: 0)]
        let line = Curve(points: control, pixelScale: 0.65)
        #expect(line.points.first == control.first && line.points.last == control.last)
        #expect(abs(line.onChord(0.67).position.x - 207.7) < 0.01)
        let bend = [CGPoint.zero, CGPoint(x: 60, y: -100), CGPoint(x: 140, y: -130), CGPoint(x: 310, y: -150)]
        let natural = Curve(points: bend)
        let outward = Curve(points: bend, pixelScale: 0.7)
        let inward = Curve(points: bend.map { CGPoint(x: -$0.x, y: $0.y) }, pixelScale: 0.7)
        #expect(outward.points.count > line.points.count)
        #expect(outward.points.count < 250)
        for n in 0...100 {
            let t = CGFloat(n) / 100
            let a = outward.onChord(t)
            let b = inward.onChord(t)
            #expect(abs(a.position.x + b.position.x) < 0.1)
            #expect(abs(a.tangent.y - b.tangent.y) < 0.005)
            #expect(a.position.distance(to: natural.onChord(t).position) < 0.8)
        }
    }

    @Test func degenerateAndHuge() {
        let points = [CGPoint.zero, CGPoint(x: 0.11, y: 0.16), CGPoint(x: 0.32, y: 0.23)]
        #expect(Curve(points: points, pixelScale: 0.01).points.last == points.last)
        let large = (0..<1200).map { CGPoint(x: $0 * 150, y: $0.isMultiple(of: 2) ? 5000 : -5000) }
        let line = Curve(points: large, pixelScale: 2)
        #expect(line.points.count <= 4096)
        #expect(line.points.last == large.last)
        #expect(line.points.allSatisfy { $0.x.isFinite && $0.y.isFinite })
    }
}
