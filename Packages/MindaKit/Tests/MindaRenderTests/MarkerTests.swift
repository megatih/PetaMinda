import CoreGraphics
import Foundation
import MindaCore
import Testing
@testable import MindaRender

struct MarkerTests {
    @Test func catalog() throws {
        let symbols = MapMarker.allCases
        #expect(symbols.count >= 90)
        #expect(Set(symbols.map(\.id)).count == symbols.count)
        #expect(symbols.allSatisfy { !$0.name.isEmpty && MapMarker(key: $0.id) == $0 })
        #expect(MapMarker(key: "a.b.gestures.thumbs_up") == .approval)
        #expect(MapMarker(key: "calendarweek.fri_cal") == .friday)
        #expect(MapMarker(key: "unrecognized.unknown") == nil)
        let writer = TypeLayout()
        for symbol in symbols {
            let drawing = MarkerDrawing(symbol, writer: writer)
            #expect(!drawing.bounds.isEmpty, "\(symbol)")
            #expect(
                CGRect(x: -1, y: -1, width: 34, height: 34).contains(drawing.bounds),
                "\(symbol) exceeds the artboard")
        }
    }

    @Test func missingAndHidden() throws {
        var map = MindMap(title: "Cities", id: "a")
        let id = try map.add(to: "a", title: "Transport", at: CGPoint(x: 410, y: 0))
        try map.modify(id) { $0.icons = ["unknown.item", "transport.plane", "people.group"] }
        let scene = try MapScene(MapFile(map: map))
        #expect(scene.unresolvedMarkers == ["unknown.item"])
        #expect(scene.badgeBounds[id]?.count == 3)
        let badges = try scene.png()
        map.theme.showIcons = false
        let plain = try MapScene(MapFile(map: map))
        #expect(plain.unresolvedMarkers.isEmpty && plain.badgeBounds.isEmpty)
        #expect(try plain.png() != badges)
        #expect(map.idea(id)?.icons.count == 3)
    }
}
