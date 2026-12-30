import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct PackageTests {
    func makeFile() -> MapFile {
        var file = MapFile(map: MindMap(title: "今日の予定"))
        file.resources = ["data/3": Data([0, 43, 255]), "preserved/extra": Data("é".utf8)]
        file.map.ideas[0].imageKey = "data/3"
        return file
    }

    @Test func roundTrip() throws {
        let original = makeFile()
        let wrapper = try NativePackage.encode(original, preview: Data([1, 2]))
        #expect(try NativePackage.decode(wrapper) == original)
        #expect(wrapper.fileWrappers?["Preview.png"]?.regularFileContents == Data([1, 2]))
        let empty = MapFile()
        #expect(try NativePackage.decode(NativePackage.encode(empty)) == empty)
    }

    @Test func diskReplacement() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Test.petaminda")
        let original = makeFile()
        try NativePackage.write(original, to: url)
        var damaged = original
        damaged.resources = [:]
        #expect(throws: MapError.missingResource) { try NativePackage.write(damaged, to: url) }
        #expect(try NativePackage.open(url) == original)
        let saved = MapFile()
        try NativePackage.write(saved, to: url)
        #expect(try NativePackage.open(url) == saved)
    }

    @Test func refusesCorruption() throws {
        let file = makeFile()
        #expect(throws: MapError.invalidFile) {
            try NativePackage.decode(FileWrapper(regularFileWithContents: Data()))
        }
        func corrupt(_ name: String, change: (Data) -> Data) throws -> FileWrapper {
            let package = try NativePackage.encode(file)
            let previous = try #require(package.fileWrappers?[name])
            package.removeFileWrapper(previous)
            package.addRegularFile(
                withContents: change(try #require(previous.regularFileContents)), preferredFilename: name)
            return package
        }
        let invalid = try corrupt("Manifest.json") { _ in Data() }
        #expect(throws: MapError.invalidFile) { try NativePackage.decode(invalid) }
        let invalidGraph = try corrupt("Map.json") { $0 + Data([0]) }
        #expect(throws: MapError.invalidFile) { try NativePackage.decode(invalidGraph) }
        let missing = try NativePackage.encode(file)
        missing.removeFileWrapper(try #require(missing.fileWrappers?["Resources"]))
        #expect(throws: MapError.invalidFile) { try NativePackage.decode(missing) }
        let newer = try corrupt("Manifest.json") { data in
            Data(
                String(decoding: data, as: UTF8.self).replacingOccurrences(
                    of: #""version":1"#, with: #""version":2"#
                ).utf8)
        }
        #expect(throws: MapError.unsupportedVersion) { try NativePackage.decode(newer) }
        let badKey = try corrupt("Manifest.json") { data in
            Data(String(decoding: data, as: UTF8.self).replacingOccurrences(of: "data/3", with: "../bad").utf8)
        }
        #expect(throws: MapError.invalidFile) { try NativePackage.decode(badKey) }
        let changed = try NativePackage.encode(file)
        let contents = try #require(changed.fileWrappers?["Resources"])
        let first = try #require(contents.fileWrappers?.first)
        contents.removeFileWrapper(first.value)
        contents.addRegularFile(withContents: Data([6]), preferredFilename: first.key)
        #expect(throws: MapError.invalidFile) { try NativePackage.decode(changed) }
    }
}
