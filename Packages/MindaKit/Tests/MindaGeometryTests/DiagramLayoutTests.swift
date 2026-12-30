import Foundation
import MindaCore
import MindaGeometry
import Testing

struct DiagramLayoutTests {
    static func sample() -> MindMap {
        var map = MindMap(title: "Dawn", id: "r")
        for i in 0..<5 {
            let id = "p\(i)"
            map.ideas.append(Idea(id: id, parent: "r", title: "Group \(i)"))
            for j in 0...i {
                map.ideas.append(Idea(id: "\(id)-\(j)", parent: id, title: "Detail \(i).\(j)"))
            }
        }
        map.ideas.append(Idea(id: "s", title: "Another tree"))
        return map
    }

    @Test func cardAndListPlacement() throws {
        var map = Self.sample()
        map.connections.append(Connection(from: "p1", to: "p3"))
        try map.applyDiagram(["p1"]) { $0.card = .list }
        try map.applyDiagram(["p2"]) {
            $0.card = .idea; $0.small = true
        }
        let sheet = try DiagramLayout(map, kind: .brainstorm)
        #expect(sheet.nodes.count == map.ideas.count)
        #expect(sheet.links.contains { $0.connection != nil })
        let list = try #require(sheet.nodes["p1"])
        let a = try #require(sheet.nodes["p1-0"])
        let b = try #require(sheet.nodes["p1-1"])
        #expect(list.shape == .list && list.frame.contains(a.frame) && list.frame.contains(b.frame))
        #expect(a.frame.midX == b.frame.midX && a.frame.maxY < b.frame.minY)
        #expect(sheet.hit(a.center) == "p1-0")
        #expect(sheet.hit(list.title.center) == "p1")
        #expect(sheet.hit(CGPoint(x: -1e8, y: -1e8)) == nil)
        #expect((sheet.nodes["p2"]?.frame.width ?? 0) < (sheet.nodes["r"]?.frame.width ?? 0))
        let start = try #require(sheet.nodes["p3"]?.center)
        let origin = try #require(sheet.nodes["p3-0"]?.center)
        let delta = CGSize(width: 123, height: 45)
        try map.applyDiagram(["p3"]) { $0.boardOffset = delta }
        let changed = try DiagramLayout(map, kind: .brainstorm)
        #expect(changed.nodes["p3"]?.center == start.offset(by: delta))
        #expect(changed.nodes["p3-0"]?.center == origin.offset(by: delta))
        #expect(changed.nodes["s"] == sheet.nodes["s"])
        try map.resetDiagramPositions(.brainstorm)
        map.diagrams.compact = true
        #expect(try DiagramLayout(map, kind: .brainstorm).bounds.width < sheet.bounds.width)
    }

    @Test func webPlacementAndFocus() throws {
        var map = Self.sample()
        let web = try DiagramLayout(map, kind: .web)
        #expect(web.nodes.count == map.ideas.count)
        #expect(web.links.count == map.ideas.count - 2)
        #expect(web.links.allSatisfy { $0.curved })
        for a in web.nodes.values {
            #expect(web.hit(a.center) == a.id)
            for b in web.nodes.values where b.id != a.id {
                #expect(
                    hypot(a.center.x - b.center.x, a.center.y - b.center.y) >= (a.frame.width + b.frame.width) / 2
                        - 0.1)
            }
        }
        map.diagrams.webCurves = false
        let cut = try DiagramLayout(map, kind: .web, focus: "p2")
        #expect(cut.order == ["p2", "p2-0", "p2-1", "p2-2"])
        #expect(cut.links.count == 3 && cut.links.allSatisfy { !$0.curved })
        let context = try DiagramLayout(map, kind: .web, focus: "p2", includeAncestors: true)
        #expect(context.order.first == "r" && context.nodes.count == 5)
        #expect(throws: MapError.missingIdea) { try DiagramLayout(map, kind: .web, focus: "missing") }
        let delta = CGSize(width: 76, height: 53)
        map.ideas[1].diagram.webOffset = delta
        let shifted = try DiagramLayout(map, kind: .web)
        #expect(shifted.nodes["p0"]?.center == web.nodes["p0"]?.center.offset(by: delta))
        #expect(shifted.nodes["p0-0"]?.center == web.nodes["p0-0"]?.center)
        map.ideas[1].collapsed = true
        let folded = try DiagramLayout(map, kind: .web)
        #expect(folded.nodes["p0-0"] == nil)
    }

    @Test func nestedContainmentAndReportingLines() throws {
        var map = Self.sample()
        let groups = try DiagramLayout(map, kind: .groups)
        #expect(groups.nodes.count == map.ideas.count && groups.links.isEmpty)
        let tree = try map.index()
        for id in tree.visible {
            let circle = try #require(groups.nodes[id])
            #expect(groups.hit(circle.title.center) == id)
            for peer in tree.siblings(of: id) where peer != id {
                let other = try #require(groups.nodes[peer])
                #expect(circle.center.distance(to: other.center) >= (circle.frame.width + other.frame.width) * 0.5)
            }
            if let parent = tree.parents[id], let outer = groups.nodes[parent] {
                let extent = circle.center.distance(to: outer.center) + circle.frame.width / 2
                #expect(extent <= outer.frame.width / 2 + 0.01)
                #expect(!outer.title.intersects(circle.frame))
            }
        }
        try map.applyDiagram(["p4"]) {
            $0.vertical = true; $0.subtitle = "Soil lead"
        }
        try map.applyDiagram(["p3"]) { $0.vertical = false }
        let chart = try DiagramLayout(map, kind: .organization)
        #expect(chart.nodes.count == map.ideas.count && chart.links.count == map.ideas.count - 2)
        for row in chart.links {
            let a = try #require(chart.nodes[row.from]), b = try #require(chart.nodes[row.to])
            #expect(a.frame.maxY < b.frame.minY)
            for (p, q) in zip(row.points, row.points.dropFirst()) { #expect(p.x == q.x || p.y == q.y) }
        }
        for a in chart.nodes.values {
            #expect(chart.hit(a.center) == a.id)
            for b in chart.nodes.values where a.id != b.id { #expect(!a.frame.intersects(b.frame)) }
        }
        #expect(chart.nodes["p4-0"]?.center.x == chart.nodes["p4-3"]?.center.x)
        #expect(chart.nodes["p3-0"]?.center.y == chart.nodes["p3-3"]?.center.y)
        #expect(chart.nodes["p4"]?.subtitle != nil)
    }

    @Test func proportionalSectors() throws {
        var map = Self.sample()
        try map.applyDiagram(["p1"]) { $0.importance = 2 }
        let radial = try DiagramLayout(map, kind: .radial)
        #expect(radial.nodes.count == map.ideas.count)
        let group = try #require(radial.nodes["p1"]?.sector)
        let other = try #require(radial.nodes["p2"]?.sector)
        #expect(abs(group.extent / other.extent - 2) < 0.0001)
        let sum = (0..<5).compactMap { radial.nodes["p\($0)"]?.sector?.extent }.reduce(0, +)
        #expect(abs(sum - 2 * .pi) < 0.0001)
        let child = try #require(radial.nodes["p1-1"]?.sector)
        #expect(abs(child.extent * 2 - group.extent) < 0.0001 && child.inner == group.outer)
        #expect(child.start > group.start && abs(child.start + child.extent - group.start - group.extent) < 0.0001)
        for node in radial.nodes.values {
            #expect(radial.hit(node.center) == node.id)
            if let sector = node.sector {
                #expect(sector.contains(node.center))
                #expect(!sector.contains(sector.origin))
            }
        }
        let zoom = try DiagramLayout(map, kind: .radial, focus: "p2")
        #expect(zoom.order.count == 4 && zoom.nodes["p2"]?.sector == nil)
        let first = try #require(zoom.nodes["p2-0"]?.sector)
        #expect(first.contains(first.point(angle: first.start + 0.001)))
        #expect(!first.contains(first.point(angle: first.start - 0.001)))
    }

    @Test func broadReportingTree() throws {
        var map = MindMap(id: "root")
        for i in 1...47 { map.ideas.append(Idea(id: String(i), parent: "root", title: "Person")) }
        let chart = try DiagramLayout(map, kind: .organization)
        #expect(chart.bounds.width / chart.bounds.height < 2.4)
        #expect(chart.nodes.count == 48)
        for link in chart.links {
            for (start, end) in zip(link.points, link.points.dropFirst()) {
                let rect = CGRect(
                    x: min(start.x, end.x), y: min(start.y, end.y), width: abs(end.x - start.x),
                    height: abs(end.y - start.y)
                ).insetBy(dx: -1, dy: -1)
                for node in chart.nodes.values where node.id != link.from && node.id != link.to {
                    #expect(!node.frame.intersects(rect))
                }
            }
        }
        var nested = MindMap(id: "r")
        for i in 0..<3 {
            let a = "a\(i)"
            nested.ideas.append(Idea(id: a, parent: "r", title: a))
            for j in 0..<(i + 1) {
                let b = a + "-\(j)"
                nested.ideas.append(Idea(id: b, parent: a, title: b))
                for k in 0..<6 { nested.ideas.append(Idea(id: b + "-\(k)", parent: b, title: "Team")) }
            }
        }
        let teams = try DiagramLayout(nested, kind: .organization)
        #expect(teams.bounds.width > teams.bounds.height * 0.75)
        let groups = try DiagramLayout(map, kind: .groups)
        for a in groups.nodes.values where a.id != "root" {
            for b in groups.nodes.values where a.id != b.id && b.id != "root" {
                #expect(a.center.distance(to: b.center) > (a.frame.width + b.frame.width) / 2)
            }
        }
    }

    @Test func deepGraphIsIterative() throws {
        var map = MindMap(id: "0")
        for i in 1...1000 { map.ideas.append(Idea(id: String(i), parent: String(i - 1), title: "Leaf")) }
        for kind in DiagramKind.allCases {
            let layout = try DiagramLayout(map, kind: kind)
            #expect(layout.nodes.count == 1001 && layout.bounds.width.isFinite && layout.bounds.height.isFinite)
        }
    }
}

extension DiagramLayoutTests {
    @Test func boardGutters() throws {
        for compact in [false, true] {
            var map = Self.sample()
            map.diagrams.compact = compact
            let layout = try DiagramLayout(map, kind: .brainstorm)
            let links = layout.links.filter { $0.from == "r" }
            #expect(links.count == 5)
            #expect(links.contains { $0.points.count >= 6 })
            for line in links {
                for other in layout.nodes.values where ![line.from, line.to].contains(other.id) {
                    for (p, q) in zip(line.points, line.points.dropFirst()) {
                        let strip = CGRect(
                            x: min(p.x, q.x) - 1, y: min(p.y, q.y) - 1, width: abs(q.x - p.x) + 2,
                            height: abs(q.y - p.y) + 2)
                        #expect(!other.frame.intersects(strip))
                    }
                }
            }
        }
    }
}
