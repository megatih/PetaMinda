import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct ShapeFillTests {
    @Test func localRangeAndCopies() throws {
        var map = MindMap(title: "Boxes", id: "r")
        let id = try map.add(to: "r", kind: .box, title: "Tint")
        let text = try map.addRoot(kind: .floating, title: "Sketch", at: CGPoint(x: 0, y: 160))
        let node = try #require(map.idea(id))
        #expect(node.effectiveFill == 1 && node.style.fillOpacity == nil)
        #expect(map.idea(text)?.effectiveFill == 0)
        map.ideas[1].style.fillOpacity = 0.375
        map.ideas[2].style.fillOpacity = 0.7
        let file = MapFile(map: map)
        let saved = try NativePackage.decode(NativePackage.encode(file))
        #expect(saved == file)
        let copy = try IMXWriter.write(file)
        let xml = try #require(MapArchive.unpack(copy.data)["data.xml"])
        #expect(String(decoding: xml, as: UTF8.self).contains("fillOpacity=37.5"))
        let loaded = try IMXReader.read(copy.data)
        #expect(loaded.map.idea(id)?.style.fillOpacity == 0.375)
        var again = loaded
        try again.map.modify(id) { $0.style.fillOpacity = 0 }
        let other = try IMXReader.read(IMXWriter.write(again).data)
        #expect(other.map.idea(id)?.effectiveFill == 0)
        try map.restoreAppearance(of: [text, id])
        #expect(map.idea(text)?.effectiveFill == 0 && map.idea(id)?.effectiveFill == 1)
        for bad in [-1, 1.01, CGFloat.infinity, CGFloat.nan] {
            map.ideas[1].style.fillOpacity = bad
            #expect(throws: MapError.invalidGraph) { try map.index() }
        }
    }
}
