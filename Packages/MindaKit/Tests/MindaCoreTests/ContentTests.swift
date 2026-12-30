import Foundation
import MindaCore
import Testing

struct ContentTests {
    @Test func contentSurvivesGraphCopies() throws {
        var file = MapFile(map: MindMap(id: "r"))
        let branch = try file.map.add(to: "r", title: "Melody")
        let tag = MapTag(name: "Practice", group: "Activity")
        let unused = MapTag(name: "Concert")
        file.map.tags = [tag, unused]
        var style = IdeaStyle()
        style.bold = true
        var start = NoteSpan("Phrase\n", style: style)
        start.alignment = "right"
        start.strike = true
        start.link = "https://example.org/scores"
        start.background = "#fff3a6"
        let note = MapNote([start, NoteSpan("練習")])
        let comment = MapComment("First take", author: "Composer")
        let reference = MapLink(name: "Score", kind: .web, address: "https://example.org")
        try file.map.modify(branch) {
            $0.content.note = note
            $0.content.comments = [comment]
            $0.content.links = [reference]
            $0.content.tagIDs = [tag.id]
        }
        try file.map.modify("r") { $0.content.note = MapNote("Other") }
        let attachment = try file.attach(Data("song".utf8), name: "score.midi", to: branch)
        let clip = try file.attach(Data([0x12, 0x34]), name: "take.wav", to: branch, audio: true, seconds: 18.2)
        #expect(file.referencedKeys.count == 2)
        #expect(clip.kind == .audio)
        #expect(note.text == "Phrase\n練習")
        #expect(try JSONDecoder().decode(MindMap.self, from: JSONEncoder().encode(file.map)) == file.map)
        let copied = try MapFragment.decode(MapFragment(file, ids: [branch]).encoded())
        #expect(copied.map.tags == [tag])
        var destination = MapFile(map: MindMap(id: "root"))
        var other = tag
        other.name = "Review"
        destination.map.tags = [other]
        let key = try #require(attachment.resourceKey)
        destination.resources[key] = Data([1])
        let id = try #require(try destination.paste(copied, into: "root").first)
        let item = try #require(destination.map.idea(id)).content
        #expect(item.note == note)
        #expect(item.comments == [comment])
        #expect(item.links.first == reference)
        #expect(item.tagIDs == [destination.map.tags[1].id])
        #expect(destination.map.tags[1].name == "Practice")
        #expect(destination.map.tags[1].id != tag.id)
        let relocated = try #require(item.links[1].resourceKey)
        #expect(relocated != key)
        #expect(destination.resources[relocated] == Data("song".utf8))
        #expect(try file.paste(copied, into: "r").count == 1)
        #expect(file.map.tags == [tag, unused])
        #expect(file.referencedKeys.count == 2)
    }

    @Test func resourcesAndRollback() throws {
        var original = MapFile(map: MindMap(id: "base"))
        let a = try original.attach(Data("Hi".utf8), name: "Hi.txt", to: "base")
        let key = try #require(a.resourceKey)
        original.resources["data.xml"] = Data()
        let child = try original.map.add(to: "base")
        try original.map.modify(child) { $0.content.links.append(a) }
        let one = try original.edited { try $0.map.remove([child]) }
        #expect(one.resources == original.resources)
        let done = try one.edited { $0.map.ideas[0].content.links = [] }
        #expect(done.resources == ["data.xml": Data()])
        #expect(original.resources[key] != nil)
        #expect(throws: MapError.missingResource) { try original.edited { $0.resources[key] = nil } }
        #expect(throws: MapError.invalidGraph) { try original.edited { $0.map.ideas[0].content.links.append(a) } }
        #expect(throws: MapError.invalidFile) { try original.attach(Data(), name: "../", to: "base") }
        #expect(throws: MapError.invalidFile) {
            try original.attach(Data(), name: "a.wav", to: "base", audio: true)
        }
        #expect(throws: MapError.missingIdea) { try original.attach(Data(), name: "a", to: "?") }
        #expect(original.resources.count == 2)
        #expect(!done.map.ideas[0].content.hasDetails)
    }

    @Test func activeDestinationsRequireValidAddresses() throws {
        #expect(MapLink(name: "Search", kind: .web, address: "HTTPS://example.com/maps").externalURL != nil)
        #expect(MapLink(name: "Mail", kind: .email, address: "name@example.org").externalURL?.scheme == "mailto")
        for address in [
            "", "https:", "https://", "javascript:1", "file:///a", "custom://example.net",
            "https://someone@example.org", "https://example.org\n",
        ] {
            #expect(MapLink(name: "Web", kind: .web, address: address).externalURL == nil)
        }
        for address in ["a", "a@b\n", "a@b?body=test", "a@b@c", "@host", "a@b%0aCc:other@test"] {
            #expect(MapLink(name: "Mail", kind: .email, address: address).externalURL == nil)
        }
        let opaque = MapLink(name: "From Windows", kind: .unresolved, address: "X:/outline.rtf")
        #expect(opaque.externalURL == nil)
        var file = MapFile()
        file.map.ideas[0].content.links = [opaque]
        try file.validate()
        let child = MapLink(name: "Children.petaminda", kind: .child, localID: UUID())
        #expect(child.externalURL == nil)
        file.map.ideas[0].content.links = [child]
        try file.validate()
        for bad in [
            MapLink(name: "Web", kind: .web, address: "a:"), MapLink(name: "Path", kind: .file),
            MapLink(name: "a", kind: .audio, resourceKey: "../a"),
            MapLink(name: "Absolute", kind: .attachment, resourceKey: "/test"),
        ] {
            #expect(throws: MapError.invalidGraph) { try file.edited { $0.map.ideas[0].content.links = [bad] } }
        }
    }

    @Test func tagsAndVisibility() throws {
        var map = MindMap(id: "r")
        let a = try map.add(to: "r")
        let tag = MapTag(name: "Important", color: "#001122")
        try map.update(tag: tag)
        try map.setTag(tag.id, on: ["r", a], enabled: true)
        try map.setTag(tag.id, on: ["r"], enabled: true)
        #expect(map.ideas[0].content.tagIDs == [tag.id])
        try map.setTag(tag.id, on: [a], enabled: false)
        #expect(map.ideas[1].content.tagIDs.isEmpty)
        var edited = tag
        edited.name = "Urgent"
        edited.group = "Status"
        try map.update(tag: edited)
        #expect(map.tags == [edited])
        #expect(throws: MapError.invalidGraph) { try map.update(tag: MapTag(name: "urgent", group: "Status")) }
        #expect(throws: MapError.invalidGraph) { try map.update(tag: MapTag(name: "  ")) }
        #expect(throws: MapError.missingIdea) { try map.setTag(tag.id, on: ["?"], enabled: true) }
        let original = map
        map.hiddenDetails = [.notes, .tags]
        #expect(map.hiddenDetails == [.notes, .tags])
        map.hiddenDetails = []
        #expect(map == original)
        map.removeTag(tag.id)
        #expect(map.tags.isEmpty && map.ideas[0].content.tagIDs.isEmpty)
        try map.modify(a) { $0.content.comments.append(MapComment("A")) }
        #expect(map.ideas[1].content.indicators == [.comments])
        #expect(map.ideas[1].content.hasDetails)
        map.ideas[1].content.tagIDs = [tag.id]
        #expect(throws: MapError.invalidGraph) { try map.index() }
    }
}
