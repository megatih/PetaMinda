import Foundation
import Testing
@testable import MindaCore

struct ArtworkCreditTests {
    let sample = ArtCredit(title: "Transit", alternative: "A passenger train", notice: "Journey by River")
    let bytes = Data([8, 32])
    let size = CGSize(width: 240, height: 240)

    @Test func repeatedAndChangedKeys() throws {
        var source = MapFile(map: MindMap(title: "Guide", id: "r"))
        let attached = try source.insertPicture(bytes, size: size, placement: .attached("r"), credit: sample)
        let floating = try source.insertPicture(bytes, size: size, placement: .floating(.zero), credit: sample)
        let first = try #require(attached)
        let second = try #require(floating)
        let key = try #require(source.map.picture(first)?.key)
        #expect(source.map.picture(second)?.alternateText == sample.alternative)
        #expect(source.map.artworkCredits == [key: sample])
        #expect(source.resources.count == 1)
        let old = try source.edited { try $0.map.deletePicture(second) }
        #expect(old.map.artworkCredits == source.map.artworkCredits)
        let new = try old.edited {
            _ = try $0.insertPicture(Data([5]), size: size, placement: .replace(first))
        }
        #expect(new.map.artworkCredits.isEmpty && new.resources[key] == nil)
        #expect(new.map.picture(first)?.alternateText == nil)
        let clip = try MapFragment.decode(MapFragment(source, ids: ["r"]).encoded())
        var destination = MapFile(map: MindMap(title: "Paper", id: "page"), resources: [key: Data([4])])
        try destination.paste(clip, into: "page")
        let remapped = try #require(destination.map.pictures.first?.key)
        #expect(remapped != key && destination.map.artworkCredits == [remapped: sample])
        #expect(destination.resources[key] == Data([4]) && destination.resources[remapped] == bytes)
        #expect(destination.map.pictures.count == 1 && destination.map.ideas[0].content.note == nil)
    }

    @Test func mapAndPictureNotices() throws {
        var file = MapFile(map: MindMap(title: "An adaptation", id: "r"))
        #expect(file.contentCredits.isEmpty)
        file.map.metadata = ["credit": "Personal draft"]
        #expect(file.contentCredits.isEmpty)
        file.map.metadata = ["example": "journey", "license": "CC BY-SA 4.0", "credit": sample.notice]
        #expect(file.contentCredits == [sample.notice])
        try file.insertPicture(bytes, size: size, placement: .background, credit: sample)
        #expect(file.contentCredits == [sample.notice])
        file.map.metadata["credit"] = "Story by Meadow"
        #expect(file.contentCredits == [sample.notice, "Story by Meadow"])
        let removed = try file.edited { $0.map.backdrop = nil }
        #expect(removed.contentCredits == ["Story by Meadow"])
        file.map.backdrop = nil
        #expect(!file.map.artworkCredits.isEmpty)
        #expect(file.contentCredits == removed.contentCredits)
        for invalid in ["", " \n", String(repeating: "x", count: 8193)] {
            file.map.metadata["credit"] = invalid
            #expect(file.contentCredits.isEmpty)
        }
        file.map.metadata["credit"] = sample.notice
        file.map.metadata["example"] = nil
        #expect(file.contentCredits.isEmpty)
    }

    @Test func validCreditOnly() throws {
        var file = MapFile(map: MindMap(title: "Example", id: "r"))
        let baseline = file
        let bad = ArtCredit(title: "Paper", alternative: "Cutout", notice: String(repeating: "x", count: 8193))
        #expect(throws: MapError.invalidFile) {
            try file.insertPicture(bytes, size: size, placement: .idea("r"), credit: bad)
        }
        #expect(file == baseline)
        try file.insertPicture(bytes, size: size, placement: .background, credit: sample)
        let backdrop = try #require(file.map.backdrop)
        #expect(file.map.artworkCredits[backdrop.key] == sample)
        #expect(try MapFragment(file, ids: ["r"]).map.artworkCredits.isEmpty)
        #expect(try file.edited { $0.map.backdrop = nil }.map.artworkCredits.isEmpty)
        file.map.artworkCredits = ["../other": bad]
        #expect(throws: MapError.invalidFile) { try file.validate() }
    }
}
