import Foundation
import Testing
@testable import MindaCore

struct PictureDescriptionTests {
    @Test func altTextIsOptionalAndTravels() throws {
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        var picture = Picture(owner: "center", key: "media/example", frame: frame)
        let original = try JSONEncoder().encode(picture)
        #expect(try JSONDecoder().decode(Picture.self, from: original).alternateText == nil)
        picture.alternateText = "A long vessel crossing a narrow bay"
        let data = try JSONEncoder().encode(picture)
        #expect(try JSONDecoder().decode(Picture.self, from: data) == picture)
        var file = MapFile(map: MindMap(title: "Ferry", id: "center"))
        file.resources[picture.key] = Data([1])
        file.map.pictures = [picture]
        try file.validate()
        #expect(try file.map.find(MapSearch("narrow bay")).first?.field == .pictures)
        _ = try file.insertPicture(Data([2]), size: frame.size, placement: .replace(picture.id))
        #expect(file.map.pictures.first?.alternateText == nil)
        file.map.pictures[0].alternateText = String(repeating: "a", count: 4097)
        #expect(throws: MapError.invalidGraph) { try file.validate() }
    }
}
