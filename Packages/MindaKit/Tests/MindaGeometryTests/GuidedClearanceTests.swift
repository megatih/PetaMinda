import Foundation
import MindaCore
import Testing
@testable import MindaGeometry

struct GuidedClearanceTests {
    @Test func slopingLettersClearTheAdjacentStroke() throws {
        for side in [-1, 1] {
            var map = MindMap(title: "Center", id: "r")
            var a = Idea(id: "a", parent: "r", title: "Upper", position: CGPoint(x: side * 450, y: 0))
            var b = Idea(id: "b", parent: "r", title: "Room for 東京", position: CGPoint(x: side * 450, y: 162))
            a.guides = [CGPoint(x: side * 161, y: 0), CGPoint(x: side * 311, y: 0)]
            b.guides = [CGPoint(x: side * 161, y: 0), CGPoint(x: side * 311, y: 150)]
            b.style.alignment = "fit"
            var strong = b.style
            strong.fontSize = 32
            b.labelRuns = [LabelRun("Room for ", style: b.style), LabelRun("東京", style: strong)]
            b.attributes["displayOrder"] = "true"
            map.ideas += [a, b]
            let scene = try BranchLayout(map)
            let upper = try #require(scene.branches["a"])
            let lower = try #require(scene.branches["b"])
            #expect(upper.forkInset == 0)
            let base = lower.labelCurve(clearance: 8 + lower.end / 2)
            let t = lower.forkInset / base.length
            #expect(t > 0.3 && t <= 0.65)
            let start = base.at(lower.reversed ? 1 - t : t)
            #expect(start.offset(32).y > 10)
            map.ideas[2].labelOffset = CGPoint(x: 4, y: 22)
            #expect(try BranchLayout(map).branches["b"]?.forkInset == 0)
            map.ideas[2].labelOffset = nil
            map.ideas[1].isHidden = true
            #expect(try BranchLayout(map).branches["b"]?.forkInset == 0)
            map.ideas[1].isHidden = false
            map.ideas[2].position = CGPoint(x: side * 145, y: 4)
            map.ideas[2].guides = [CGPoint(x: side * 115, y: 0)]
            let short = try #require(BranchLayout(map).branches["b"])
            #expect(short.forkInset <= short.labelCurve(clearance: 8 + short.end / 2).length * 0.65 + 0.1)
        }
    }
}
