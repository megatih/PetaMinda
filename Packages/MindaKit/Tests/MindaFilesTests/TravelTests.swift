import Foundation
import MindaCore
import MindaRender
import Testing
@testable import MindaFiles

struct TravelTests {
    @Test func bundleLinks() throws {
        var file = try OfficeDocumentTests().example()
        let one = UUID(), two = UUID()
        let name = "Ferry.pdf"
        let first = MapLink(name: name, kind: .file, localID: one)
        let second = MapLink(name: name, kind: .file, localID: two)
        file.map.ideas[0].content.links += [
            first, second, MapLink(name: "Missing", kind: .unresolved, address: "/Volumes/Archive"),
        ]
        file.map.ideas[3].content.links.append(MapLink(name: name, kind: .file, localID: one))
        file.resources["legacy.xml"] = Data("Stale content".utf8)
        let embedded = try file.attach(Data("plan".utf8), name: "Field.txt", to: "dig")
        let local = [
            one: PackItem(name: name, data: Data("ticket".utf8)),
            two: PackItem(name: name, data: Data("times".utf8)),
        ]
        let result = try TravelPack.write(file, including: local)
        #expect(result.notices.contains(.disconnected) && result.notices.contains(.included))
        let parts = try MapArchive.unpack(result.data)
        #expect(parts.keys.allSatisfy { $0.hasPrefix("Map.petaminda/") })
        let preview = try #require(parts["Map.petaminda/Preview.png"])
        #expect(MapImage.decode(preview) != nil)
        let text = String(decoding: try #require(parts["Map.petaminda/Map.json"]), as: UTF8.self)
        #expect(!text.contains(one.uuidString) && !text.contains("/Volumes/") && !text.contains("legacy.xml"))
        let copy = try TravelPack.read(result.data)
        let links = copy.map.ideas[0].content.links
        #expect(links[0].kind == .attachment && links[0].id == first.id)
        #expect(links[2].kind == .unresolved && links[2].address.isEmpty)
        #expect(links[0].resourceKey == copy.map.ideas[3].content.links.last?.resourceKey)
        #expect(links[0].resourceKey != links[1].resourceKey)
        let embedKey = try #require(embedded.resourceKey)
        #expect(copy.resources[embedKey] == Data("plan".utf8))
        #expect(copy.resources["legacy.xml"] == nil && copy.resources.count == copy.referencedKeys.count)
        #expect(file.map.ideas[0].content.links[0] == first)
        let again = try TravelPack.write(copy)
        #expect(try TravelPack.read(again.data) == copy)
        #expect(throws: MapError.invalidFile) {
            try TravelPack.write(file, including: [one: PackItem(name: "../File", data: Data())])
        }
        #expect(throws: MapError.missingResource) {
            try TravelPack.write(file, including: [UUID(): PackItem(name: "Different", data: Data())])
        }
    }

    @Test func emptyAndCorrupt() throws {
        let file = MapFile()
        let portable = try TravelPack.write(file)
        #expect(try TravelPack.read(portable.data) == file)
        let entries = try MapArchive.unpack(portable.data)
        for key in [
            "Other.json", "Map.petaminda/Resources/../Temp", "Map.petaminda/Resources/05",
            "Map.petaminda/Manifest.json", "Map.petaminda/Map.json",
        ] {
            var parts = entries
            parts[key] = Data("x".utf8)
            #expect(throws: (any Error).self) { try TravelPack.read(MapArchive.pack(parts)) }
        }
        var bad = file
        bad.map.ideas[0].content.links = [MapLink(name: "Not portable", kind: .file, localID: UUID())]
        let native = try NativePackage.encode(bad)
        var illegal = entries
        for key in ["Map.json", "Manifest.json"] {
            illegal["Map.petaminda/" + key] = native.fileWrappers?[key]?.regularFileContents
        }
        #expect(throws: MapError.invalidFile) { try TravelPack.read(MapArchive.pack(illegal)) }
    }
}
