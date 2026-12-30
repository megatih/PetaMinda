import Foundation
import MindaCore

/// BIFF continuation records carry a fresh encoding flag only when
/// character data resumes. Formatting and phonetic runs have no flag.
struct StringTableReader {
    let parts: [BinaryBlock]
    private var page = 0
    private var offset = 8

    static func read(_ parts: [BinaryBlock]) throws -> [String] {
        guard let first = parts.first else { throw MapError.invalidFile }
        let count = try first.int(4)
        guard count <= 65_536 else { throw MapError.limitExceeded }
        var reader = Self(parts: parts)
        var result = [String]()
        for _ in 0..<count { result.append(try reader.next()) }
        return result
    }
    private mutating func advance() throws {
        page += 1
        offset = 0
        guard page < parts.count else { throw MapError.invalidFile }
    }
    private mutating func next() throws -> String {
        if offset == parts[page].count { try advance() }
        let start = parts[page]
        let length = try start.word(offset)
        let flags = try start.byte(offset + 2)
        offset += 3
        let runs = flags & 8 == 0 ? 0 : try start.word(offset)
        if flags & 8 != 0 { offset += 2 }
        let phonetics = flags & 4 == 0 ? 0 : try start.int(offset)
        if flags & 4 != 0 { offset += 4 }
        var wide = flags & 1 != 0
        var units = [UInt16]()
        while units.count < length {
            if offset == parts[page].count {
                try advance()
                wide = try parts[page].byte(0) & 1 != 0
                offset = 1
            }
            let chunk = parts[page]
            let width = wide ? 2 : 1
            let n = min(length - units.count, (chunk.count - offset) / width)
            guard n > 0 else { throw MapError.invalidFile }
            for _ in 0..<n {
                let value = try wide ? chunk.word(offset) : chunk.byte(offset)
                units.append(UInt16(value))
                offset += width
            }
        }
        var skip = 4 * runs + phonetics
        while skip > 0 {
            if offset == parts[page].count { try advance() }
            let n = min(skip, parts[page].count - offset)
            skip -= n; offset += n
        }
        return String(decoding: units, as: UTF16.self)
    }
}
