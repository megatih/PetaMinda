import Foundation
import MindaCore
import Testing
@testable import MindaRender

struct ShapeFillTests {
    @Test func styleAndFrame() throws {
        var map = MindMap(title: "Canvas", id: "r")
        let id = try map.add(to: "r", kind: .box, title: "New")
        var paths = Set<Data>()
        let box = try #require(map.ideas.firstIndex(where: { $0.id == id }))
        map.ideas[box].style.fill = "#DA5064"
        map.ideas[box].style.ink = "#351131"
        for shape in [
            "rectangle", "boxEllipse", "boxCloud", "boxWaveRectangle", "boxStarFive", "boxStar", "boxCallout",
            "boxExplosion", "boxBracket",
        ] {
            map.ideas[box].style.shape = shape
            map.ideas[box].style.fillOpacity = nil
            let plain = try MapScene(MapFile(map: map))
            map.ideas[box].style.fillOpacity = 0.3
            let file = MapFile(map: map)
            let scene = try MapScene(file)
            #expect(plain.labelBounds == scene.labelBounds && scene.bounds == plain.bounds)
            let svg = try Artwork(file).svg(ArtworkSize())
            let text = String(decoding: svg.data, as: UTF8.self)
            #expect(text.contains("fill=\"#DA5064\" fill-opacity=\"0.3\""))
            #expect(text.contains("stroke=\"#351131\""))
            #expect(paths.insert(try scene.png()).inserted)
            #expect(try scene.png() != plain.png())
        }
    }

    @Test func textAndSymbols() throws {
        var map = MindMap(title: "Map", id: "r")
        let text = try map.addRoot(kind: .floating, title: "Key", at: CGPoint(x: 44, y: 136))
        let symbol = try map.addFlow(.decision, at: CGPoint(x: 284, y: 180))
        let base = try MapScene(MapFile(map: map))
        try map.modify(text) {
            $0.style.fill = "#FF9911"; $0.style.fillOpacity = 0.36
        }
        let tint = try MapScene(MapFile(map: map))
        #expect(try tint.png() != base.png())
        try map.modify(symbol) { $0.style.fillOpacity = 0.2 }
        let flow = try MapScene(MapFile(map: map))
        #expect(try flow.png() != tint.png())
        #expect(base.labelBounds == flow.labelBounds)
    }
}
