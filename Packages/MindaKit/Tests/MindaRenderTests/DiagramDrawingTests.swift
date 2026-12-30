import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Testing

struct DiagramDrawingTests {
    private func sample() throws -> MapFile {
        var file = MapFile(map: MindMap(title: "Shared streets", id: "r"))
        for (i, title) in ["Safety", "Urban habitat", "Open markets", "文化"].enumerated() {
            var node = Idea(id: "g\(i)", parent: "r", title: title)
            node.style.ink = file.map.theme.palette[i]
            node.diagram.subtitle = "Working group \(i+1)"
            if i == 1 { node.diagram.card = .list }
            file.map.ideas.append(node)
            for j in 0..<3 {
                var leaf = Idea(id: "b\(i)-\(j)", parent: node.id, title: ["Pilot", "Review", "Expand"][j])
                leaf.style.ink = node.style.ink
                if j == 1 { leaf.icons = ["emoji:🌐"] }
                file.map.ideas.append(leaf)
            }
        }
        try file.map.connect("b0-0", to: "b1-1", title: "Interview")
        return file
    }

    @Test func drawingsAreDistinctAndEditable() throws {
        let file = try sample()
        let size = CGSize(width: 860, height: 620)
        var seen = Set<Data>()
        for kind in DiagramKind.allCases {
            let page = try DiagramScene(file, kind: kind)
            let image = try page.png(size: size)
            #expect(MapImage.decode(image)?.width == 860)
            #expect(seen.insert(image).inserted)
            for id in page.layout.order {
                let node = try #require(page.layout.nodes[id])
                let path = try #require(page.shapes[id])
                #expect(path.contains(node.center))
                let label = try #require(page.labels[id])
                #expect(!label.isEmpty && page.bounds.intersects(label))
            }
            let edited = try file.edited { $0.map.ideas[0].title = "Accessible neighborhoods" }
            #expect(try DiagramScene(edited, kind: kind).png(size: size) != image)
            #expect(try DiagramScene(file, kind: kind).png(size: size) == image)
            #expect(throws: MapError.limitExceeded) { try page.png(size: .zero) }
        }
    }

    @Test func noManufacturedTitlesOrCrossedLabels() throws {
        var file = try sample()
        try file.map.modify("b2-1") { $0.title = "" }
        for kind in DiagramKind.allCases {
            let scene = try DiagramScene(file, kind: kind)
            #expect(scene.labels["b2-1"] == nil)
            #expect(scene.shapes["b2-1"] != nil)
            if [.brainstorm, .web, .organization].contains(kind) {
                let connection = try #require(file.map.connections.first)
                let route = try #require(scene.relationships[connection.id])
                let start = try #require(scene.labels[connection.from])
                let end = try #require(scene.labels[connection.to])
                #expect(!start.contains(route.start))
                #expect(!end.contains(route.end))
            }
        }
    }

    @Test func mediaDisclosuresAndChanges() throws {
        var file = try sample()
        let tile = try MapScene(MapFile()).png(size: CGSize(width: 130, height: 110))
        try file.map.convert("b1-0", to: .box)
        try file.insertPicture(tile, size: CGSize(width: 130, height: 110), placement: .idea("b1-0"))
        try file.insertPicture(tile, size: CGSize(width: 130, height: 110), placement: .attached("b1-1"))
        try file.setDiagramBackdrop(tile, for: .web)
        file.map.ideas[2].diagram.fill = "#191920"
        file.map.ideas[2].diagram.textColor = "#FFFFFF"
        file.map.ideas[2].diagram.bold = true
        file.map.ideas[2].diagram.pointSize = 18
        file.map.ideas[3].diagram.small = true
        file.map.ideas[5].collapsed = true
        for kind in DiagramKind.allCases {
            let page = try DiagramScene(file, kind: kind)
            #expect(page.layout.nodes["b1-0"] == nil)
            #expect(page.disclosures["g1"] != nil)
        }
        try file.map.showAll()
        file.map.diagrams.business = true
        for paper in DiagramPaper.allCases {
            file.map.diagrams.boardPaper = paper
            let scene = try DiagramScene(file, kind: .brainstorm)
            #expect(scene.pictures["b1-0"] != nil && scene.pictures["b1-1"] != nil)
            #expect(try !scene.png(size: CGSize(width: 550, height: 430)).isEmpty)
        }
        for kind in [DiagramKind.web, .groups, .organization] {
            let page = try DiagramScene(file, kind: kind)
            #expect(page.pictures["b1-0"] != nil)
        }
        file.map.diagrams.webImages = false
        file.map.diagrams.groupImages = false
        #expect(try DiagramScene(file, kind: .web).pictures.isEmpty)
        #expect(try DiagramScene(file, kind: .groups).pictures.isEmpty)
    }
}

extension DiagramDrawingTests {
    @Test func readableHubAndHeader() throws {
        var file = MapFile(map: MindMap(title: "Olive grove", id: "main"))
        for title in ["Rainwater", "Fruit"] { _ = try file.map.add(to: "main", title: title) }
        let radial = try DiagramScene(file, kind: .radial)
        let frame = try #require(radial.disclosures["main"])
        let hub = try #require(radial.layout.nodes["main"])
        for x in [frame.minX, frame.maxX] {
            for y in [frame.minY, frame.maxY] { #expect(hub.contains(CGPoint(x: x, y: y))) }
        }
        let group = try DiagramScene(file, kind: .groups)
        let label = try #require(group.labels["main"])
        let heading = try #require(group.layout.nodes["main"]?.title)
        #expect(label.width >= heading.width * 0.62)
        #expect(label.height >= 12)
        #expect(heading.contains(label))
    }
}
