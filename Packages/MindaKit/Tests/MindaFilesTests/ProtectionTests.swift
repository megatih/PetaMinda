import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct ProtectionTests {
    let phrase = "café by the harbor ⛵️"
    @Test func nativeRoundTrip() throws {
        var file = MapFile(map: MindMap(title: "Coastal geology", id: "a"))
        let sample = Data("Private field measurements".utf8)
        _ = try file.attach(sample, name: "Results.txt", to: "a")
        file.resources["unused.bin"] = Data([4, 7])
        let key = try DocumentKey(password: phrase)
        let first = try ProtectedMap(file, key: key)
        let second = try ProtectedMap(file, key: key)
        #expect(first.bytes != second.bytes)
        #expect(first.bytes.range(of: Data(file.map.title.utf8)) == nil)
        #expect(first.bytes.range(of: sample) == nil)
        let root = try first.package()
        #expect(Set(root.fileWrappers?.keys.map { $0 } ?? []) == ["Protected.pmeta"])
        #expect(throws: MapError.invalidFile) { try NativePackage.decode(root) }
        #expect(try ProtectedMap.native(in: NativePackage.encode(file)) == nil)
        let reloaded = try #require(try ProtectedMap.native(in: root))
        let result = try reloaded.unlock(password: phrase.decomposedStringWithCanonicalMapping)
        #expect(result.file == file)
        #expect(try second.read(key: result.key) == file)
        try key.verify(phrase)
        #expect(throws: ProtectionError.credentials) { try reloaded.unlock(password: "not mine") }
        #expect(throws: ProtectionError.credentials) { try key.verify("other phrase") }
        #expect(throws: ProtectionError.credentials) { try second.read(key: DocumentKey(password: phrase)) }
        #expect(throws: ProtectionError.password) { try DocumentKey(password: "") }
        #expect(throws: ProtectionError.password) {
            try DocumentKey(password: String(repeating: "x", count: 4097))
        }
        root.addRegularFile(withContents: sample, preferredFilename: "Map.json")
        #expect(throws: MapError.invalidFile) { try ProtectedMap.native(in: root) }
    }

    @Test func travelArchive() throws {
        let file = MapFile(map: MindMap(title: "2027 observations"))
        let pack = try TravelPack.write(file)
        #expect(try ProtectedMap.travel(pack.data) == nil)
        let sealed = try ProtectedMap(travel: pack.data, password: phrase)
        #expect(throws: MapError.invalidFile) { try sealed.package() }
        #expect(throws: (any Error).self) { try TravelPack.read(sealed.bytes) }
        let parsed = try #require(try ProtectedMap.travel(sealed.bytes))
        let result = try parsed.unlock(password: phrase)
        #expect(result.file == file)
        let saved = try ProtectedMap(result.file, key: result.key)
        #expect(try saved.unlock(password: phrase).file == file)
        #expect(throws: MapError.invalidFile) { try ProtectedMap.travel(saved.bytes) }
        #expect(throws: MapError.invalidFile) { try ProtectedMap.travel(Data(parsed.bytes.prefix(12))) }
        let malformed = try ProtectedMap(travel: Data("not a map".utf8), password: phrase)
        #expect(throws: MapError.invalidFile) { try malformed.unlock(password: phrase) }
    }

    @Test func invalidMembers() throws {
        let key = try DocumentKey(password: phrase)
        let sealed = try ProtectedMap(MapFile(), key: key)
        func member(_ bytes: Data) -> FileWrapper {
            FileWrapper(directoryWithFileWrappers: ["Protected.pmeta": FileWrapper(regularFileWithContents: bytes)]
            )
        }
        #expect(throws: MapError.invalidFile) { try ProtectedMap.native(in: member(Data())) }
        var changed = sealed.bytes
        changed[changed.endIndex - 1] ^= 1
        let damaged = try #require(try ProtectedMap.native(in: member(changed)))
        #expect(throws: ProtectionError.credentials) { try damaged.read(key: key) }
        let folder = FileWrapper(directoryWithFileWrappers: [
            "Protected.pmeta": FileWrapper(directoryWithFileWrappers: [:])
        ])
        #expect(throws: MapError.invalidFile) { try ProtectedMap.native(in: folder) }
    }

    @Test func cancellation() async throws {
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            _ = try DocumentKey(password: phrase)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
