import CoreGraphics
import Foundation
import MindaCore
import MindaFiles
import Testing

struct DecorationPackageTests {
    @Test func roundTripNewDrawing() throws {
        var map = MindMap(title: "Networks", id: "r")
        let first = try map.add(to: "r", kind: .box, title: "Station")
        let second = try map.add(to: "r", title: "Library")
        let line = try map.connect(first, to: second, title: "Backup")
        try map.changeConnection(line) {
            $0.appearance?.start = .circle
            $0.appearance?.route = .straight
            $0.appearance?.pattern = .dots
            $0.appearance?.opacity = 0.5
        }
        let group = try map.enclose([first, second], title: "Campus")
        try map.changeBoundary(group) {
            $0.shape = .cloud
            $0.includesDescendants = false
            $0.fillOpacity = 0.7
        }
        try map.modify(second) { $0.labelOffset = CGPoint(x: 24, y: 36) }
        let file = MapFile(map: map)
        #expect(try NativePackage.decode(NativePackage.encode(file)) == file)
        let old = MapFile(map: MindMap())
        let oldBytes = try JSONEncoder().encode(old.map)
        #expect(!String(decoding: oldBytes, as: UTF8.self).contains("boundaries"))
        #expect(try JSONDecoder().decode(MindMap.self, from: oldBytes).boundaries.isEmpty)
    }
}
