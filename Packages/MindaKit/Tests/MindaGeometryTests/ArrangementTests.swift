import CoreGraphics
import Foundation
import MindaCore
import Testing
@testable import MindaGeometry

struct ArrangementTests {
    private func tree() throws -> MindMap {
        var map = MindMap(title: "Library", id: "r")
        for i in 0..<8 {
            let key = String(i)
            let x = CGFloat(i) * 12 + 30
            map.ideas.append(Idea(id: key, parent: "r", title: key, position: CGPoint(x: x, y: 20)))
            for n in 0..<(i % 4 + 1) {
                map.ideas.append(
                    Idea(
                        id: key + "-" + String(n), parent: key, kind: n % 2 == 0 ? .box : .branch,
                        title: "A chapter", position: CGPoint(x: x + 5, y: 2)))
            }
        }
        return map
    }

    @Test func condenseOnce() throws {
        var map = try tree()
        map.arrangement.automatic = true
        map.arrangement.centered = false
        map.arrangement.spacing = 1.5
        let settings = map.arrangement
        try map.arrange()
        let plain = map
        try map.arrange(condensing: true)
        #expect(map.arrangement == settings)
        #expect(abs(map.idea("0")!.position.x) < abs(plain.idea("0")!.position.x))
        #expect(map.ideas.contains { $0.position.y < 0 })
        let once = map
        try map.arrange(condensing: true)
        #expect(map == once)
        try map.arrange()
        #expect(map == plain)
        try map.modify("0-0") { $0.position = CGPoint(x: 780, y: -216) }
        try map.modify("1") { $0.pinned = true }
        let original = map
        try map.arrange(from: ["0-0", "1", "1-0"], condensing: true)
        #expect(map.idea("0-0")!.position.x < 780)
        #expect(map.idea("0-0")?.position.y == -216)
        #expect(map.idea("0") == original.idea("0"))
        #expect(map.idea("1") == original.idea("1"))
        #expect(map.idea("1-0") != original.idea("1-0"))
        #expect(map.idea("2") == original.idea("2"))
        #expect(map.arrangement == settings)
        try map.modify("0-0") { $0.position = CGPoint(x: -1500, y: 36) }
        try map.arrange(from: ["0-0"], condensing: true)
        let final = try #require(map.idea("0-0"))
        #expect(final.position.x > -1500 && final.position.x < map.idea("0")!.position.x)
        #expect(final.position.y == 36)
        try map.modify("0-0") { $0.isHidden = true }
        #expect(throws: MapError.missingIdea) { try map.arrange(from: ["0-0"], condensing: true) }
    }

    @Test func deterministicPlacement() throws {
        var map = try tree()
        map.arrangement.balanced = true
        try map.arrange()
        let a = map
        try map.arrange()
        #expect(map == a)
        #expect(map.idea("r")?.position == .zero)
        #expect(map.ideas.contains { $0.position.x > 0 } && map.ideas.contains { $0.position.x < 0 })
        for idea in map.ideas where idea.parent != nil {
            let parent = try #require(idea.parent.flatMap { map.idea($0) })
            #expect(abs(idea.position.x) > abs(parent.position.x))
            #expect(idea.position.isMapPoint)
        }
        let one = try #require(map.idea("0"))
        map.arrangement.compact = true
        try map.arrange()
        #expect(abs(map.idea("0")!.position.x) < abs(one.position.x))
        map.arrangement.balanced = false
        map.arrangement.centered = false
        map.arrangement.spacing = 1.5
        try map.arrange()
        #expect(map.idea("0")!.position.y >= 0)
        #expect(map.idea("0")!.position.x.sign == one.position.x.sign)
        let before = map
        try map.arrange(from: ["0"], measuring: ["0-0": CGSize(width: 580, height: 50)])
        #expect(map.idea("1") == before.idea("1"))
        #expect(map.idea("0") == before.idea("0"))
        #expect(map.idea("0-0")!.position != before.idea("0-0")!.position)
    }

    @Test func pinnedHiddenAndOversize() throws {
        var map = try tree()
        try map.modify("2") {
            $0.pinned = true; $0.guides = [CGPoint(x: 64, y: 20)]
        }
        try map.modify("3") { $0.collapsed = true }
        try map.modify("4") { $0.isHidden = true }
        try map.modify("5") { $0.guides = [.zero] }
        let initial = map
        try map.arrange()
        #expect(map.idea("2") == initial.idea("2"))
        #expect(map.idea("3-0") == initial.idea("3-0"))
        #expect(map.idea("4") == initial.idea("4"))
        #expect(map.idea("5")?.guides == [])
        #expect(throws: MapError.missingIdea) { try map.arrange(from: ["?"]) }
        #expect(throws: MapError.missingIdea) { try map.arrange(from: ["4"]) }
        map.arrangement.spacing = .infinity
        #expect(throws: MapError.invalidGraph) { try map.index() }
        var deep = MindMap(id: "0")
        for i in 1...10_000 {
            deep.ideas.append(Idea(id: String(i), parent: String(i - 1), title: "Leaf"))
        }
        try deep.arrange()
        #expect(deep.ideas[10_000].position.x > deep.ideas[9_999].position.x)
        #expect(deep.ideas.allSatisfy { $0.position.isMapPoint })
    }

    @Test func alignByBounds() throws {
        let base = try tree()
        let selection: Set<String> = ["0", "1", "2", "0-0"]
        for command in ArrangementCommand.allCases {
            var map = base
            try map.modify("1") { $0.position = CGPoint(x: 90, y: 150) }
            try map.modify("2") { $0.position = CGPoint(x: 200, y: 15) }
            var frames = [IdeaID: CGRect]()
            for id in selection {
                let cell = try #require(map.idea(id))
                frames[id] = CGRect(
                    center: cell.position, size: CGSize(width: id == "1" ? 40 : 20, height: id == "1" ? 50 : 20))
            }
            try map.align(selection, using: command, frames: frames)
            let new = ["0", "1", "2"].map { id in
                CGRect(center: map.idea(id)!.position, size: frames[id]!.size)
            }
            let values: [CGFloat] =
                switch command {
                case .left: new.map(\.minX)
                case .center: new.map(\.midX)
                case .right: new.map(\.maxX)
                case .top: new.map(\.minY)
                case .middle: new.map(\.midY)
                case .bottom: new.map(\.maxY)
                case .horizontal: gaps(new.sorted { $0.midX < $1.midX }, x: true)
                case .vertical: gaps(new.sorted { $0.midY < $1.midY }, x: false)
                }
            #expect(Set(values).count == 1)
            #expect(map.idea("0-0")!.position.x - map.idea("0")!.position.x == 5)
        }
        var map = base
        #expect(throws: MapError.missingIdea) { try map.align(["0"], using: .left, frames: [:]) }
        #expect(throws: MapError.missingIdea) { try map.align(["0", "1"], using: .horizontal, frames: [:]) }
    }
    private func gaps(_ boxes: [CGRect], x: Bool) -> [CGFloat] {
        zip(boxes, boxes.dropFirst()).map { a, b in x ? b.minX - a.maxX : b.minY - a.maxY }
    }

    @Test func gridCoordinates() {
        var grid = MapArrangement()
        let p = CGPoint(x: -67, y: 117)
        #expect(grid.snapped(p) == p)
        grid.snap = true
        grid.grid = 20
        #expect(grid.snapped(p) == CGPoint(x: -60, y: 120))
        #expect(grid.displayStep(scale: 1) == 20)
        #expect(grid.displayStep(scale: 0.1) >= 120)
        #expect(grid.displayStep(scale: 0) == 0)
        grid.grid = 0
        #expect(grid.snapped(p) == p)
    }
}
