import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct AudioCopyTests {
    func sound() -> Data {
        var wave = OfficeBytes()
        wave.bytes(Data("RIFF".utf8)); wave.u32(8036); wave.bytes(Data("WAVEfmt ".utf8)); wave.u32(16)
        wave.u16(1); wave.u16(1); wave.u32(16000); wave.u32(32000); wave.u16(2); wave.u16(16)
        wave.bytes(Data("data".utf8)); wave.u32(8000)
        for i in 0..<4000 { wave.u16(Int(12_000 * sin(Double(i) * 0.124))) }
        return wave.data
    }

    @Test func clipsAndWave() throws {
        var file = MapFile(map: MindMap(title: "Plans / weekly", id: "r"))
        let other = try file.map.add(to: "r", title: "..")
        #expect(throws: AudioCopyError.none) { try AudioCopy.write(file) }
        let bytes = sound()
        let first = try file.attach(bytes, name: "Note.wav", to: "r", audio: true, seconds: 0.25)
        let second = try file.attach(bytes, name: "Note.wav", to: other, audio: true, seconds: 0.25)
        let result = try MapArchive.unpack(AudioCopy.write(file).data)
        #expect(result.count == 2 && result.values.allSatisfy { $0 == bytes })
        #expect(!result.keys.contains { $0.contains("..") || !$0.hasSuffix(".wav") })
        let selected = try MapArchive.unpack(AudioCopy.write(file, wave: true, selection: [second.id]).data)
        #expect(selected.count == 1)
        let clip = try #require(selected.values.first)
        let block = BinaryBlock(clip)
        #expect(try block.word(20) == 1 && block.word(22) == 1 && block.int(24) == 16_000 && block.word(34) == 16)
        #expect(try block.int(40) == 8000)
        #expect(clip.suffix(8000) == bytes.suffix(8000))
        #expect(throws: AudioCopyError.none) { try AudioCopy.write(file, selection: []) }
        #expect(throws: MapError.missingResource) { try AudioCopy.write(file, selection: [UUID()]) }
        let key = try #require(first.resourceKey)
        file.resources[key] = Data("Unknown".utf8)
        #expect(throws: AudioCopyError.invalid) { try AudioCopy.write(file) }
    }
}
