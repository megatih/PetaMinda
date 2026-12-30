import Foundation
import MindaCore
import MindaGeometry
import Testing

struct SlideCameraTests {
    @Test func rotatedCornersAndViewportInvariance() throws {
        let rect = CGRect(x: 315, y: -50, width: 370, height: 110)
        let area = CGSize(width: 960, height: 540)
        var adjustment = SlideCamera()
        for turn in stride(from: 0.0, through: 360.0, by: 13.0) {
            adjustment.rotation = turn
            let shot = try SlideViewpoint(bounds: rect, size: area, framing: adjustment)
            let result = rect.applying(shot.transform)
            #expect(CGRect(origin: .zero, size: area).contains(result))
            #expect(abs(result.midX - 480) < 0.001 && abs(result.midY - 270) < 0.001)
        }
        adjustment.offset = CGSize(width: 0.25, height: -0.1)
        let shot = try SlideViewpoint(bounds: rect, size: area, framing: adjustment)
        let center = rect.center.applying(shot.transform)
        #expect(abs(center.x - 720) < 0.001 && abs(center.y - 216) < 0.001)
        let small = try SlideViewpoint(bounds: rect, size: CGSize(width: 480, height: 270), framing: adjustment)
        #expect(abs(shot.scale - 2 * small.scale) < 0.0001)
        #expect(throws: PresentationError.invalidFraming) {
            try SlideViewpoint(bounds: .null, size: area, framing: adjustment)
        }
    }

    @Test func interpolatedPoseUsesShortestPath() throws {
        let area = CGSize(width: 1000, height: 600)
        let rect = CGRect(x: -500, y: 42, width: 700, height: 130)
        var style = SlideCamera()
        style.rotation = 345
        let start = try SlideViewpoint(bounds: rect, size: area, framing: style)
        style.rotation = 15
        style.zoom = 2
        let end = try SlideViewpoint(bounds: rect.offsetBy(dx: 500, dy: 250), size: area, framing: style)
        let halfway = start.toward(end, fraction: 0.5, bounce: false)
        #expect(cos(halfway.angle) > 0.999)
        #expect(abs(halfway.scale - sqrt(start.scale * end.scale)) < 0.001)
        #expect(start.toward(end, fraction: -1, bounce: true) == start)
        #expect(start.toward(end, fraction: 1, bounce: true) == end)
        #expect(start.toward(end, fraction: 0.5, bounce: true).scale < halfway.scale)
    }
}
