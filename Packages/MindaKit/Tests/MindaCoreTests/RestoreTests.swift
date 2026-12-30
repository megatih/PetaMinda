import Foundation
import Testing
@testable import MindaCore

struct RestoreTests {
    @Test func customAndBase() throws {
        var map = MindMap(title: "Family", id: "root")
        let one = try map.add(to: "root")
        let two = try map.add(to: "root", kind: .box)
        let three = try map.add(to: two, title: "Survey")
        let shape = try map.addFlow(.merge, at: CGPoint(x: 240, y: 140))
        let floating = try map.addRoot(kind: .floating, title: "Margin", at: CGPoint(x: 80, y: 120))
        let ids: Set<IdeaID> = ["root", one, two, three, shape, floating]
        let base = map
        for i in map.ideas.indices {
            map.ideas[i].style.fontSize = 90
            map.ideas[i].style.text = "#101633"
            map.ideas[i].style.ink = "#955623"
            map.ideas[i].style.underline = true
        }
        #expect(throws: MapError.missingIdea) { try map.restoreAppearance(of: ids.union(["absent"])) }
        #expect(map.ideas.first?.style.fontSize == 90)
        try map.restoreAppearance(of: ids)
        #expect(base == map)
        var theme = MapDesign()
        theme.graphics.boxShape = "boxEllipse"
        theme.type.body = "Menlo"
        theme.colors.branches = ["#843620", "#253673"]
        try map.apply(theme)
        let original = map
        try map.modify(two) {
            $0.style.shape = "rectangle"
            $0.style.ink = "#777777"
            $0.style.strokeWidth = 31
            $0.attributes["displayShadow"] = "true"
        }
        try map.modify(three) {
            $0.style.fontFamily = "Georgia"
            $0.style.ink = "#118811"
        }
        let custom = map
        try map.restoreAppearance(of: [three])
        #expect(map.idea(three) == original.idea(three))
        #expect(map.idea(two) == custom.idea(two))
        try map.restoreAppearance(of: [two])
        #expect(map == original)
    }
}
