import Foundation
import MindaCore
import Testing

struct PictureTests {
    @Test func positioningAndSharedResources() throws {
        var file = MapFile(map: MindMap(id: "r"))
        let branch = try file.map.add(to: "r", title: "Glider")
        let bytes = Data([0x10, 0x20])
        let size = CGSize(width: 1000, height: 500)
        let attached = try #require(try file.insertPicture(bytes, size: size, placement: .attached(branch)))
        let first = try #require(file.map.picture(attached))
        #expect(first.owner == branch)
        #expect(first.relative && first.frame.width == first.frame.height * 2)
        let center = try #require(try file.insertPicture(bytes, size: size, placement: .attached("r")))
        #expect(file.map.picture(center)?.relative == false)
        let point = CGPoint(x: 360, y: -240)
        let floating = try #require(try file.insertPicture(bytes, size: size, placement: .floating(point)))
        #expect(file.map.picture(floating)?.frame.midX == point.x)
        try file.insertPicture(bytes, size: size, placement: .background)
        try file.insertPicture(bytes, size: size, placement: .idea("r"))
        try file.insertPicture(bytes, size: size, placement: .icons([branch, "r"]))
        try file.map.toggleIcon("emoji:🪂", on: [branch, "r"])
        try file.map.toggleIcon("tick", on: [branch])
        try file.map.toggleIcon("tick", on: [branch])
        try file.validate()
        #expect(file.resources.count == 1 && file.referencedKeys == [first.key])
        #expect(file.map.backdrop?.key == first.key)
        #expect(file.map.ideas[0].imageKey == first.key)
        #expect(file.map.ideas[0].icons == ["local:" + first.key, "emoji:🪂"])
        let part = try MapFragment(file, ids: [branch])
        #expect(part.map.pictures.count == 1 && part.map.backdrop == nil)
        var target = MapFile(map: MindMap(id: "a"), resources: [first.key: Data([1])])
        let copy = try #require(try target.paste(part, into: "a").first)
        let relocated = try #require(target.map.pictures.first?.key)
        #expect(target.map.idea(copy)?.icons.first == "local:" + relocated)
        #expect(target.resources[relocated] == bytes && relocated != first.key)
        let replacement = try file.edited { candidate in
            try candidate.insertPicture(Data([0x33]), size: size, placement: .replace(attached))
        }
        #expect(replacement.resources.count == 2 && replacement.map.picture(attached)?.frame == first.frame)
        #expect(replacement.map.picture(attached)?.key != first.key)
        let reduced = try replacement.edited { try $0.map.deletePicture(attached) }
        #expect(reduced.resources == file.resources)
    }

    @Test func faultsDoNotLeaveOrphans() throws {
        var file = MapFile(map: MindMap(id: "r"))
        let b = try file.map.add(to: "r")
        let data = Data([44])
        let size = CGSize(width: 44, height: 80)
        #expect(throws: MapError.invalidFile) { try file.insertPicture(data, size: .zero, placement: .background) }
        #expect(throws: MapError.invalidFile) {
            try file.insertPicture(Data(), size: size, placement: .background)
        }
        #expect(throws: MapError.missingIdea) {
            try file.insertPicture(data, size: size, placement: .attached("?"))
        }
        #expect(throws: MapError.invalidGraph) { try file.insertPicture(data, size: size, placement: .idea(b)) }
        #expect(throws: MapError.missingIdea) {
            try file.insertPicture(data, size: size, placement: .replace("?"))
        }
        #expect(throws: MapError.missingIdea) { try file.map.deletePicture("?") }
        #expect(throws: MapError.missingIdea) { try file.map.toggleIcon("x", on: ["?"]) }
        #expect(throws: MapError.invalidGraph) { try file.map.toggleIcon("emoji:two", on: ["r"]) }
        #expect(throws: MapError.invalidGraph) { try file.edited { $0.map.ideas[0].iconSize = -2 } }
        #expect(throws: MapError.missingResource) {
            try file.edited { $0.map.ideas[0].icons = ["local:media/lost"] }
        }
        #expect(file.resources.isEmpty)
        try file.insertPicture(data, size: size, placement: .background)
        #expect(throws: MapError.invalidGraph) { try file.edited { $0.map.backdrop?.opacity = 3 } }
    }
}
