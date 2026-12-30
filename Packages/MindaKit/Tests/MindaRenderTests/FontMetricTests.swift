import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct FontMetricTests {
    @Test func deviceAdvanceTable() throws {
        let table = Data([0, 0, 0, 2, 0, 0, 0, 8, 11, 9, 0, 4, 9, 5, 0, 0, 13, 10, 2, 5, 10, 7, 0, 0])
        #expect(DeviceAdvances(table, pixels: 11, count: 4)?[2] == 9)
        let second = try #require(DeviceAdvances(table, pixels: 13, count: 4))
        #expect(second[1] == 5)
        #expect(second[0] == 2)
        #expect(second[4] == nil)
        #expect(DeviceAdvances(table, pixels: 12, count: 4) == nil)
        #expect(DeviceAdvances(table, pixels: 13, count: 7) == nil)
        #expect(DeviceAdvances(table.dropLast(), pixels: 13, count: 4) == nil)
        #expect(DeviceAdvances(Data(), pixels: 13, count: 4) == nil)
        #expect(DeviceAdvances(Data(repeating: 255, count: 32), pixels: 13, count: 4) == nil)
        #expect(DeviceAdvances(Data(repeating: 0, count: 32), pixels: 13, count: 4) == nil)
    }

    @Test func proportionalGothic() throws {
        var map = MindMap(title: "Root", id: "a")
        let id = try map.add(to: "a", title: "Region", at: CGPoint(x: 750, y: 0))
        map.theme.widths = [4, 4, 4]
        let path = try #require(BranchLayout(map).branches[id])
        var style = IdeaStyle()
        style.fontFamily = "ＭＳ Ｐゴシック"
        style.fontSize = 20
        let type = TypeLayout()
        func block(_ text: String) -> CGRect {
            type.branch(text, style: style, path: path, iconSpace: 0, resolution: 1).extent
        }
        #expect(block("開始日").width == 60)
        #expect(block("第1週").width <= 51)
        #expect(block("社会（Social）").width < 136)
        #expect(block("ドローン").width < 80)
        #expect(!block("説明🎨図").isEmpty)
        style.fontFamily = "MS UI Gothic"
        #expect(block("Budget").width < 70)
    }

    @Test func captionAllowanceIsAppliedOnce() throws {
        var map = MindMap(title: "Chart", id: "a")
        let id = try map.add(to: "a", title: "調査", at: CGPoint(x: 600, y: 0))
        map.theme.widths = [5, 5, 5]
        let path = try #require(BranchLayout(map).branches[id])
        let type = TypeLayout()
        var style = IdeaStyle()
        style.fontFamily = "MS PGothic"
        for scale: CGFloat in [0.55, 0.58, 0.68] {
            style.fontSize = 12 / scale
            let text = type.branch("調査", style: style, path: path, iconSpace: 0, resolution: scale)
            let height = (text.baseline.at(0).position.y - text.extent.minY) * scale
            #expect(abs(height - (12 + 2 * scale - 1)) < 0.01)
        }
        style.fontSize = 20
        let run = type.branch("甲1乙", style: style, path: path, iconSpace: 0)
        #expect(abs(run.extent.width - 50) < 0.01)
    }

    @Test func legacyBaselineDistinguishesTaper() throws {
        var map = MindMap(title: "Climb", id: "a")
        map.theme.widths = [20, 8, 4]
        let id = try map.add(to: "a", title: "Mountain", at: CGPoint(x: 500, y: 0))
        let path = try #require(BranchLayout(map).branches[id])
        let type = TypeLayout()
        let text = type.branch("Hill", style: IdeaStyle(), path: path, iconSpace: 0, resolution: 1)
        let tip = text.baseline.at(1)
        #expect(abs(tip.position.y + 12) < 0.02)
        map.theme.widths = [4, 4, 4]
        let uniform = try #require(BranchLayout(map).branches[id])
        let straight = type.branch("Hill", style: IdeaStyle(), path: uniform, iconSpace: 0, resolution: 1)
        #expect(abs(straight.baseline.at(1).position.y + 10) < 0.02)
    }
}
