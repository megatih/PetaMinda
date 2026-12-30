import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct FlowDrawingTests {
    @Test func distinctSymbolsAndLabels() throws {
        var seen = Set<Data>()
        for symbol in FlowSymbol.allCases {
            var map = MindMap(title: "Start", id: "root")
            let id = try map.addFlow(symbol, at: CGPoint(x: 360, y: 120), title: "Step")
            try map.modify(id) { $0.size = CGSize(width: 150, height: 80) }
            let item = try #require(map.idea(id))
            let path = BoxDrawing.path(for: item, box: BoxGeometry(item))
            #expect(path.contains(item.position))
            #expect(BoxGeometry(item).envelope.insetBy(dx: -0.1, dy: -0.1).contains(path.boundingBoxOfPath))
            let scene = try MapScene(MapFile(map: map))
            let bounds = try #require(scene.labelBounds[id])
            #expect(path.contains(bounds.center))
            #expect(scene.hit(item.position) == id)
            seen.insert(try scene.png())
            try map.modify(id) {
                $0.size = symbol.size; $0.title = "Longer label which wraps safely"
            }
            let resized = try MapScene(MapFile(map: map))
            #expect(BoxGeometry(map.idea(id)!).content.contains(resized.labelBounds[id]!))
        }
        #expect(seen.count == FlowSymbol.allCases.count)
    }

    @Test func diagramRoutes() throws {
        var map = MindMap(title: "Start", id: "root")
        let a = try map.addFlow(.decision, at: CGPoint(x: 250, y: 0))
        let b = try map.addFlow(.terminal, at: CGPoint(x: 580, y: 140))
        let edge = try map.connect(a, to: b)
        let scene = try MapScene(MapFile(map: map))
        let line = try #require(scene.relationships[edge])
        #expect(line.anchors.first == CGPoint(x: 340, y: 0))
        #expect(line.anchors.last == CGPoint(x: 502, y: 140))
        #expect(line.anchors.count == 4)
        #expect(scene.bounds.width > 600)
    }

    @Test func naturalTextWidths() throws {
        var map = MindMap(id: "root")
        let narrow = try map.add(to: "root", title: "ill")
        let wide = try map.add(to: "root", title: "WWW")
        let long = try map.add(to: "root", title: "A chapter on the history of forests and rivers")
        let measured = try MapScene.measuredLabels(map)
        #expect(measured[narrow]!.width < measured[wide]!.width)
        try map.arrange(measuring: measured)
        let scene = try MapScene(MapFile(map: map))
        let rendered = try #require(scene.labelBounds[long])
        #expect(rendered.width > 0.9 * measured[long]!.width)
    }

    @Test func layerOrder() throws {
        var map = MindMap(title: "", id: "a")
        let b = try map.addRoot(title: "", at: .zero)
        try map.modify(b) {
            $0.style.fill = "#FF0000"; $0.style.layer = -3
        }
        let first = try MapScene(MapFile(map: map))
        try map.modify(b) { $0.style.layer = 5 }
        let last = try MapScene(MapFile(map: map))
        #expect(try first.png() != last.png())
        #expect(first.hit(.zero) == "a")
        #expect(last.hit(.zero) == b)
    }
}
