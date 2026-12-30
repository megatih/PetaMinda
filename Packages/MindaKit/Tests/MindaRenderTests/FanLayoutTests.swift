import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct FanLayoutTests {
    @Test func unequalForks() throws {
        for profile in 1...3 {
            var map = MindMap(title: "Topics", id: "root")
            for direction: CGFloat in [-1, 1] {
                let key = try map.add(to: "root", title: "Common parent", at: CGPoint(x: direction * 210, y: 0))
                for (index, title) in [
                    "A short title", "A much longer title about the weather", "High winds", "When did it start?",
                    "Next step", "Storm damage", "Emergencies",
                ].enumerated() {
                    let child = try map.add(to: key, title: title)
                    if index % 3 == 0 { try map.modify(child) { $0.icons = ["symbols.tick"] } }
                    if index == 5 {
                        for _ in 0..<3 { _ = try map.add(to: child, title: "A detail") }
                    }
                }
            }
            map.theme.organic = profile
            map.arrangement.compact = true
            try map.arrange(measuring: MapScene.measuredLabels(map))
            let scene = try MapScene(MapFile(map: map))
            for (key, rect) in scene.labelBounds where key != "root" {
                let title = try #require(map.idea(key)?.title)
                #expect(scene.hit(rect.center) == key, "Profile \(profile) · \(title)")
                let geometry = try #require(scene.layers.first { $0.owners.first == key && $0.title })
                guard case .shape(let text, _, _, _) = geometry.geometry else { throw MapError.invalidFile }
                for item in scene.layers where item.bounds.intersects(rect) && item.owners.first != key {
                    guard case .shape(let path, _, _, _) = item.geometry else { continue }
                    #expect(!text.value.intersects(path.value), "Profile \(profile) · \(title)")
                }
            }
        }
    }
}
