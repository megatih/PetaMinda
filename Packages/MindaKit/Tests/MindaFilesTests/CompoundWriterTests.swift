import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct CompoundWriterTests {
    @Test func streams() throws {
        for sizes in [
            [0], [4, 509], [63, 64, 65], [4095, 4096, 4097], [7_900_001, 520, 1], [66049, 4095, 4081],
        ] {
            var input = [String: Data]()
            for (n, size) in sizes.enumerated() {
                input[["PowerPoint Document", "Pictures", "Current User"][n]] = Data(
                    repeating: UInt8(n + 1), count: size)
            }
            let bytes = try CompoundWriter.encode(input)
            let again = try CompoundWriter.encode(input)
            #expect(bytes.elementsEqual(again))
            let file = try CompoundFile(bytes)
            for (name, stream) in input {
                let result = try file.read([name])
                guard result.count == stream.count else { Issue.record("Wrong length for \(name)"); continue }
                #expect(result.elementsEqual(stream))
            }
            #expect(throws: MapError.unsupportedVersion) { try file.read(["Unknown"]) }
        }
    }

    @Test func malformed() throws {
        for invalid: [String: Data] in [
            [:], ["": Data()], ["A": Data(), "a": Data()], ["/": Data()],
            [String(repeating: "a", count: 32): Data()], ["a": Data(), "b": Data(), "c": Data(), "d": Data()],
        ] {
            #expect(throws: MapError.invalidFile) { try CompoundWriter.encode(invalid) }
        }
        var big = try CompoundWriter.encode(["Large": Data(repeating: 1, count: 8_000_003)])
        let first = try BinaryBlock(big).int(68)
        big.replaceSubrange(512 + first * 512..<516 + first * 512, with: [0xff, 0xff, 0xff, 0xff])
        #expect(throws: MapError.invalidFile) { try CompoundFile(big) }
        big.replaceSubrange(72..<76, with: [0xff, 0xff, 0xff, 0xff])
        #expect(throws: MapError.invalidFile) { try CompoundFile(big) }
    }
}
