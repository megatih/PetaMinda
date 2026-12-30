import AVFAudio
import Foundation
import MindaCore
import MindaFiles
import Testing
import UniformTypeIdentifiers
@testable import PetaMinda

@MainActor struct TravelWindowTests {
    @Test func selectedDocuments() async throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let article = dir.appending(path: "Tickets.txt")
        let content = Data("Advance ticket".utf8)
        try content.write(to: article)
        let child = dir.appending(path: "Child.petaminda")
        var linked = MapFile(map: MindMap(title: "Timetable", id: "b"))
        linked.map.ideas[0].content.links = [MapLink(name: "Parent", kind: .child, localID: UUID())]
        try NativePackage.write(linked, to: child)
        var file = try Starter.rail()
        let first = UUID(), second = UUID()
        file.map.ideas[0].content.links = [
            MapLink(name: "Tickets.txt", kind: .file, localID: first),
            MapLink(name: "Child", kind: .child, localID: second),
        ]
        let doc = MapDocument(file)
        let editor = EditorSession(document: doc)
        var request = MapOutput(file: file, revision: doc.revision)
        request.kind = .petapack
        #expect(request.type == .petaPack && request.filename.hasSuffix(".petapack"))
        let initial = try await OutputWorker.prepare(request, file: file)
        #expect(
            try TravelPack.read(initial.file.data).map.ideas[0].content.links.allSatisfy { $0.kind == .unresolved }
        )
        request.linkedFiles = [first: article, second: child]
        let output = try await OutputWorker.prepare(request, file: file)
        let url = dir.appending(path: "Tour.petapack")
        try await request.save(output, to: url, editor: editor)
        let item = try ExchangeContent.read(Data(contentsOf: url), type: .petaPack)
        guard case .map(let copy) = item else { Issue.record("Expected an editable copy"); return }
        let links = copy.map.ideas[0].content.links
        let text = try #require(links.first?.resourceKey)
        #expect(copy.resources[text] == content)
        let key = try #require(links.last?.resourceKey)
        let bytes = try #require(copy.resources[key])
        let inner = try TravelPack.read(bytes)
        #expect(inner.map.title == "Timetable" && inner.map.ideas[0].content.links[0].kind == .unresolved)
        #expect(links.last?.name == "Child.petapack")
        #expect(doc.file == file)
        request.linkedFiles = [first: url]
        #expect(!request.valid(url, editor: editor))
        request.linkedFiles = [first: dir.appending(path: "Absent.txt")]
        await #expect(throws: (any Error).self) { try await OutputWorker.prepare(request, file: file) }
        request.linkedFiles = [second: article]
        await #expect(throws: (any Error).self) { try await OutputWorker.prepare(request, file: file) }
    }

    @Test func audioCopy() async throws {
        var file = MapFile(map: MindMap(title: "Recordings", id: "a"))
        let clip = try AudioTests().silence()
        let link = try file.attach(clip, name: "Test.wav", to: "a", audio: true, seconds: 0.25)
        _ = try file.attach(clip, name: "Test.wav", to: "a", audio: true, seconds: 0.25)
        var request = MapOutput(file: file, revision: 0)
        request.kind = .audio
        request.wave = true
        request.recordings = [link.id]
        #expect(request.type == .zip && request.filename.hasSuffix(".zip"))
        let copy = try await OutputWorker.prepare(request, file: file)
        let archive = try MapArchive.unpack(copy.file.data)
        let bytes = try #require(archive.values.first)
        let player = try AVAudioPlayer(data: bytes)
        #expect(archive.count == 1 && abs(player.duration - 0.25) < 0.005)
    }
}
