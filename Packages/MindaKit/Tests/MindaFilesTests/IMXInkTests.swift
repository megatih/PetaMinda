import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaFiles

struct IMXInkTests {
    private func tree(profile: Int, mirror: CGFloat = 1) -> MapFile {
        var map = MindMap(title: "Circuit", id: "r")
        map.theme.widths = [24.25, 8.5, 3.5, 1.75]
        map.theme.organic = profile
        func item(_ id: String, _ parent: String, _ x: CGFloat, _ y: CGFloat, _ box: Bool = false) -> Idea {
            var node = Idea(
                id: id, parent: parent, kind: box ? .box : .branch, title: id,
                position: CGPoint(x: x * mirror, y: y))
            if box { node.size = CGSize(width: 136, height: 60) }
            return node
        }
        map.ideas += [
            item("a", "r", 340, -141), item("b", "a", 636, 2),
            item("c", "b", 902, -89, true), item("d", "c", 1270, -160),
            item("e", "a", 678, -213, true), item("f", "a", 382, -134),
            item("g", "b", 875, 2),
        ]
        return MapFile(map: map)
    }

    private func difference(_ lhs: MindMap, _ rhs: MindMap) throws -> (point: CGFloat, width: CGFloat) {
        let a = try BranchLayout(lhs), b = try BranchLayout(rhs)
        #expect(a.branches.keys == b.branches.keys)
        var position: CGFloat = 0, width: CGFloat = 0
        for (id, path) in a.branches {
            let other = try #require(b.branches[id])
            width = max(width, abs(path.start - other.start), abs(path.end - other.end))
            for i in 0...32 {
                let t = CGFloat(i) / 32
                position = max(position, path.curve.at(t).position.distance(to: other.curve.at(t).position))
            }
        }
        return (position, width)
    }

    @Test(arguments: [1, 2, 3, 4, 5, 6]) func drawing(profile: Int) throws {
        for sign: CGFloat in [1, -1] {
            let file = tree(profile: profile, mirror: sign)
            let before = file
            let archive = try IMXWriter.write(file)
            let copy = try IMXReader.read(archive.data)
            let first = try difference(file.map, copy.map)
            #expect(first.point < 0.1)
            #expect(first.width < 0.01)
            let again = try IMXReader.read(IMXWriter.write(copy).data)
            let next = try difference(copy.map, again.map)
            #expect(next.point < 0.0001)
            #expect(next.width < 0.0001)
            #expect(copy.map.ideas.map(\.guides) == again.map.ideas.map(\.guides))
            #expect(file == before)
        }
    }

    @Test func controlsAndAlignment() throws {
        var file = tree(profile: 2)
        let tokens = ["alignLabelStart", "alignLabelMiddle", "alignLabelEnd", "labelSpaced"]
        let ids = ["a", "b", "d", "g"]
        for (id, label) in zip(ids, ["start", "center", "end", "fit"]) {
            try file.map.modify(id) { $0.style.alignment = label }
        }
        try file.map.modify("b") {
            $0.guides = [CGPoint(x: 425, y: -86), CGPoint(x: 574, y: -12)]
            $0.style.startWidth = 13.75
            $0.style.endWidth = 2.125
            $0.iconSize = 27
            $0.icons = ["symbol.tick"]
        }
        let archive = try IMXWriter.write(file)
        let copy = try IMXReader.read(archive.data)
        #expect(archive.notices.contains(.icons))
        let xml = try #require(copy.resources["data.xml"])
        let document = try XMLTree.read(xml)
        let edges = try #require(document.child("root")?.children.filter { $0.name == "branch" })
        for (id, name) in zip(ids, tokens) {
            let edge = try #require(edges.first { $0["target"] == id })
            let style = IMXStyle(edge["style"])
            #expect(style["branchLabelAlign"] == name)
            if id != "g" {
                let controls = try #require(try edge.child("mxGeometry")?.controlPoints())
                #expect((1...8).contains(controls.count))
                if id == "b" { #expect(controls.count == 2) }
                #expect(style["noEdgeStyle"] == "0")
            }
        }
        let result = try difference(file.map, copy.map)
        #expect(result.point < 0.1 && result.width < 0.01)
    }

    @Test func hiddenAndCollapsed() throws {
        var file = tree(profile: 3)
        try file.map.modify("b") { $0.collapsed = true }
        try file.map.modify("e") { $0.isHidden = true }
        let archive = try IMXWriter.write(file)
        #expect(archive.notices.contains(.stroke))
        var copy = try IMXReader.read(archive.data)
        let first = try difference(file.map, copy.map)
        #expect(first.point < 0.1 && first.width < 0.01)
        for id in ["b", "e"] {
            try file.map.modify(id) {
                $0.collapsed = false; $0.isHidden = false
            }
            try copy.map.modify(id) {
                $0.collapsed = false; $0.isHidden = false
            }
        }
        // A copy keeps the folded width as an explicit endpoint when opened
        // out again. All revealed children must retain their own widths.
        let style = try #require(copy.map.idea("b")?.style)
        #expect(style.endWidth == file.map.theme.widths.last)
        let foldedWidth = file.map.theme.widths.last
        try file.map.modify("b") { $0.style.endWidth = foldedWidth }
        let next = try difference(file.map, copy.map)
        #expect(next.point < 0.1 && next.width < 0.01)
    }

    @Test func storedWidthsAreNotAnOverride() throws {
        var old = tree(profile: 1)
        old.map.metadata["model"] = "5.1.0"
        old.map.theme.widths = [25, 6, 2]
        try old.map.modify("a") {
            $0.style.startWidth = 42; $0.style.endWidth = 16
        }
        let copy = try IMXReader.read(IMXWriter.write(old).data)
        let branch = try #require(try BranchLayout(copy.map).branches["a"])
        #expect(branch.start == 25 && branch.end == 6)
        #expect(copy.map.idea("a")?.guides.isEmpty == true)
    }
}
