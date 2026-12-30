import CoreGraphics
import MindaCore
import Testing
@testable import MindaGeometry

struct PresentationGeometryTests {
    @Test func attachmentUsesGuideIntervals() throws {
        let bend = CGPoint(x: 10, y: 0)
        let curve = Curve(points: [.zero, bend, CGPoint(x: 10, y: 90)])
        #expect(curve.onChord(0.1).position.distance(to: bend) < 0.001)
        #expect(curve.onChord(3).position == CGPoint(x: 10, y: 90))
        #expect(curve.onChord(-1).position == .zero)
        #expect(Curve(points: [.zero]).onChord(0.5).position == .zero)
        #expect(curve.at(0.1).position.distance(to: bend) > 0.01)
    }

    @Test func burstConnectsBehindBorder() throws {
        var map = MindMap(title: "Reserve", id: "a")
        let box = try map.add(to: "a", kind: .box, title: "Estuary", at: CGPoint(x: 350, y: 0))
        try map.modify(box) {
            $0.size = CGSize(width: 200, height: 80)
            $0.style.shape = "boxExplosion"
        }
        let child = try map.add(to: box, title: "Tide", at: CGPoint(x: 800, y: 50))
        let paths = try BranchLayout(map)
        #expect(paths.branches[box]?.curve.points.last?.x == 250)
        #expect(paths.branches[child]?.curve.points.first?.x == 450)
    }

    @Test func terminalBoxAndHandle() throws {
        var map = MindMap(title: "Article", id: "root")
        map.metadata["model"] = "6.0.0"
        map.theme.widths = [32, 8, 1]
        let tip = try map.add(to: "root", kind: .box, title: "First", at: CGPoint(x: 400, y: 0))
        try map.modify(tip) {
            $0.style.alignment = "left"; $0.style.shape = "boxCallout"
        }
        let terminal = try BranchLayout(map)
        #expect(terminal.branches[tip]?.end == 1)
        _ = try map.add(to: tip, title: "Second", at: CGPoint(x: 850, y: 0))
        #expect(try BranchLayout(map).branches[tip]?.end == 8)
        let idea = try #require(map.idea(tip))
        let geometry = BoxGeometry(idea)
        let area = geometry.labelArea(for: idea, legacy: true)
        #expect(area.minX == geometry.content.minX + 15)
        #expect(area.maxX <= geometry.content.maxX)
        #expect(geometry.labelArea(for: idea, legacy: false) == geometry.textArea)
    }

    @Test func offsetLabelCurve() throws {
        var map = MindMap(title: "Weather", id: "a")
        map.theme.widths = [20, 10, 2]
        let right = try map.add(to: "a", title: "Sun", at: CGPoint(x: 300, y: 0))
        let left = try map.add(to: "a", title: "Rain", at: CGPoint(x: -300, y: 0))
        let layout = try BranchLayout(map)
        for id in [left, right] {
            let branch = try #require(layout.branches[id])
            let label = branch.labelCurve()
            #expect(label.points[0].x < label.points.last!.x)
            #expect(abs(label.at(0.5).position.y + 13.5) < 0.2)
            #expect(abs(branch.labelObstruction(on: label) - map.ideas[0].size.width / 2) < 1.5)
        }
    }

    @Test func inheritedWeightsAndDecorations() throws {
        var map = MindMap(title: "Grove", id: "a")
        map.metadata["model"] = "6.0.0"
        map.theme.widths = [41, 9, 1]
        let first = try map.add(to: "a", kind: .box, title: "Soil", at: CGPoint(x: 300, y: 0))
        let child = try map.add(to: first, title: "Water", at: CGPoint(x: 650, y: 0))
        try map.modify(first) {
            $0.style.startWidth = 41
            $0.style.endWidth = 41
            $0.style.shape = "boxEllipse"
            $0.size = CGSize(width: 150, height: 80)
        }
        try map.modify(child) {
            $0.style.startWidth = 9; $0.style.endWidth = 9
        }
        let layout = try BranchLayout(map)
        #expect(layout.branches[first]?.start == 41)
        #expect(layout.branches[first]?.end == 9)
        #expect(layout.branches[child]?.start == 9)
        #expect(layout.branches[child]?.end == 1)
        #expect(layout.branches[first]?.curve.points.last?.x == 195)
        #expect(layout.branches[child]?.curve.points.first?.x == 405)
        var asset = Picture(owner: first, key: "soil", frame: CGRect(x: 7, y: 8, width: 75, height: 50))
        asset.offset = CGPoint(x: 5, y: 700)
        #expect(layout.frame(for: asset, in: map).origin == CGPoint(x: 232, y: -32))
        map.metadata = [:]
        #expect(try BranchLayout(map).branches[first]?.end == 41)
        #expect(try BranchLayout(map).branches[child]?.end == 9)
    }

    @Test func decorativeBounds() {
        var box = Idea(id: "idea", parent: "a", kind: .box, title: "Growth")
        box.size = CGSize(width: 200, height: 80)
        box.style.strokeWidth = 3
        for (name, size) in [
            ("boxExplosion", CGSize(width: 320, height: 160)),
            ("boxBracket", CGSize(width: 244, height: 80)),
            ("boxCloud", CGSize(width: 230, height: 115)),
            ("boxWaveRectangle", CGSize(width: 200, height: 130)),
            ("rectangle", box.size),
        ] {
            box.style.shape = name
            let shape = BoxGeometry(box)
            #expect(shape.envelope.size == size)
            #expect(shape.envelope.center == box.position)
        }
        box.attributes["spacingLeft"] = "75"
        box.attributes["spacingRight"] = "6"
        #expect(BoxGeometry(box).textArea.minX == -25)
        #expect(BoxGeometry(box).textArea.maxX == 94)
    }
}
