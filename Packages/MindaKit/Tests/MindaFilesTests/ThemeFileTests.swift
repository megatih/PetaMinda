import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import MindaFiles

struct ThemeFileTests {
    @Test func ranksAndAppearance() throws {
        var map = MindMap(title: "Seeds", id: "topic")
        let a = try map.add(to: "topic", title: "Sun")
        let b = try map.add(to: "topic", title: "Rain")
        try map.modify(a) { $0.icons = ["Star"] }
        let width = try #require(try MapScene.measuredLabels(map)[a]?.width)
        var design = MapDesign()
        design.graphics.numbering = true
        design.graphics.shadows = true
        design.graphics.icons = false
        try map.apply(design, parts: [.graphics], to: [a])
        #expect(try map.branchRanks(in: map.index()) == [a: 1])
        #expect(try MapScene.measuredLabels(map)[a]?.width ?? 0 > width)
        let first = try MapScene(MapFile(map: map))
        #expect(first.badgeBounds[a] == nil)
        try map.reorder(a, to: 1)
        #expect(try map.branchRanks(in: map.index()) == [a: 2])
        design.graphics.icons = true
        try map.apply(design)
        try map.arrange(measuring: MapScene.measuredLabels(map))
        let file = MapFile(map: map)
        let read = try NativePackage.decode(NativePackage.encode(file))
        #expect(file == read)
        #expect(try read.map.branchRanks(in: read.map.index()) == [a: 2, b: 1])
        #expect(read.map.idea(a)?.title == "Sun")
        let scene = try MapScene(read)
        #expect(scene.badgeBounds[a]?.isEmpty == false)
        let output = try Artwork(read).pdf(ArtworkSize())
        #expect(output.starts(with: Data("%PDF".utf8)))
    }

    @Test func angularLabels() throws {
        for sign: CGFloat in [-1, 1] {
            for profile in [4, 5] {
                var map = MindMap(title: "Plan", id: "c")
                let a = try map.add(to: "c", title: "First", at: CGPoint(x: sign * 374, y: -244))
                let b = try map.add(to: a, title: "Next", at: CGPoint(x: sign * 576, y: -98))
                var design = MapDesign()
                design.graphics.organic = profile
                try map.apply(design)
                let scene = try MapScene(MapFile(map: map))
                for id in [a, b] {
                    let node = try #require(map.idea(id))
                    let path = try #require(scene.layout.branches[id])
                    let baseline = path.labelCurve()
                    let frame = try #require(scene.labelBounds[id])
                    #expect(baseline.at(0).position.y == baseline.at(1).position.y)
                    #expect(baseline.at(0).position.x < baseline.at(1).position.x)
                    #expect(frame.maxY < node.position.y - 3)
                    #expect(frame.height < node.style.fontSize * 1.35)
                    #expect(path.atScale(0.25).labelCurve().at(0.5).angle == 0)
                }
            }
        }
    }

    @Test func samples() throws {
        var file = MapFile(map: MindMap(title: "Science", id: "r"))
        for text in ["Observe", "Measure", "Decide"] {
            let id = try file.map.add(to: "r", title: text)
            _ = try file.map.add(to: id, kind: .box, title: "水")
            _ = try file.map.add(to: id, title: "Foliage")
        }
        for design in DesignCatalog.themes {
            var copy = file
            try copy.map.apply(design)
            try copy.map.arrange(measuring: MapScene.measuredLabels(copy.map))
            let saved = try NativePackage.decode(NativePackage.encode(copy))
            #expect(saved == copy)
            let scene = try MapScene(saved)
            #expect(scene.labelBounds.count == file.map.ideas.count)
            #expect(scene.labelBounds.values.allSatisfy({ scene.bounds.insetBy(dx: -1, dy: -1).contains($0) }))
            let image = try scene.image(size: CGSize(width: 408, height: 306), padding: 20)
            #expect(image.width == 408)
        }
    }
}
