import Foundation
import MindaCore

/// Little-endian reads from a bounded view. Offsets are relative to the view.
struct BinaryBlock {
    let bytes: Data
    var count: Int { bytes.count }
    init(_ bytes: Data) { self.bytes = bytes }
    func byte(_ p: Int) throws -> Int {
        guard p >= 0, p < count else { throw MapError.invalidFile }
        return Int(bytes[bytes.startIndex + p])
    }
    func word(_ p: Int) throws -> Int { try byte(p) | (byte(p + 1) << 8) }
    func int(_ p: Int) throws -> Int { try word(p) | (word(p + 2) << 16) }
    func double(_ p: Int) throws -> Double {
        try Double(bitPattern: UInt64(int(p)) | (UInt64(int(p + 4)) << 32))
    }
    func slice(_ p: Int, _ size: Int) throws -> BinaryBlock {
        guard p >= 0, size >= 0, p <= count - size else { throw MapError.invalidFile }
        let first = bytes.startIndex + p
        return BinaryBlock(bytes[first..<first + size])
    }
    func string(_ offset: Int, length: Int, wide: Bool) throws -> String {
        let part = try slice(offset, length * (wide ? 2 : 1))
        if !wide { return String(decoding: part.bytes.map(UInt16.init), as: UTF16.self) }
        guard let value = String(data: part.bytes, encoding: .utf16LittleEndian) else {
            throw MapError.invalidFile
        }
        return value
    }
}

/// The legacy table payloads use CFB 3. A v4 file can also be read when its
/// allocation table spans additional DIFAT sectors. No stream is executed.
package struct CompoundFile {
    private let sectors: BinaryBlock
    private let size: Int
    private let fat: [Int]
    private let directory: BinaryBlock
    private let miniStart: Int
    private let miniCount: Int
    private static let end = 0xffff_fffe

    package init(_ data: Data) throws {
        guard data.count <= 64 * 1024 * 1024 else { throw MapError.limitExceeded }
        let header = BinaryBlock(data)
        guard data.starts(with: [0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1]), header.count >= 512,
            try header.word(28) == 0xfffe, try header.word(32) == 6, try header.int(56) == 4096
        else { throw MapError.invalidFile }
        let major = try header.word(26), shift = try header.word(30)
        guard major == 3 && shift == 9 || major == 4 && shift == 12 else {
            throw MapError.unsupportedVersion
        }
        let sectorLength = 1 << shift
        guard data.count.isMultiple(of: sectorLength) else { throw MapError.invalidFile }
        size = sectorLength
        sectors = try header.slice(sectorLength, data.count - sectorLength)
        let count = try header.int(44)
        let extra = try header.int(72)
        let perSector = sectorLength / 4 - 1
        guard count > 0, count <= sectors.count / sectorLength,
            extra == (max(0, count - 109) + perSector - 1) / perSector
        else { throw MapError.invalidFile }
        var indices = [Int]()
        var seen = Set<Int>()
        for i in 0..<min(109, count) { indices.append(try header.int(76 + i * 4)) }
        var next = try header.int(68)
        for _ in 0..<extra {
            guard seen.insert(next).inserted else { throw MapError.invalidFile }
            let page = try sectors.slice(next * sectorLength, sectorLength)
            for i in 0..<min(perSector, count - indices.count) {
                indices.append(try page.int(4 * i))
            }
            next = try page.int(perSector * 4)
        }
        guard extra == 0 || next == Self.end else { throw MapError.invalidFile }
        var allocation = [Int]()
        for index in indices {
            guard seen.insert(index).inserted else { throw MapError.invalidFile }
            let sector = try sectors.slice(index * sectorLength, sectorLength)
            for position in stride(from: 0, to: sectorLength, by: 4) {
                allocation.append(try sector.int(position))
            }
        }
        fat = allocation
        miniStart = try header.int(60)
        miniCount = try header.int(64)
        directory = try Self.chain(header.int(48), in: sectors, using: allocation, width: sectorLength)
        guard try directory.byte(66) == 5 else { throw MapError.invalidFile }
    }

    private static func chain(_ initial: Int, in storage: BinaryBlock, using table: [Int], width: Int) throws
        -> BinaryBlock
    {
        var result = Data()
        var seen = Set<Int>()
        var at = initial
        while at != end {
            guard table.indices.contains(at), seen.insert(at).inserted else { throw MapError.invalidFile }
            result.append(try storage.slice(at * width, width).bytes)
            at = table[at]
        }
        return BinaryBlock(result)
    }

    private func stream(_ at: Int) throws -> Data {
        let first = try directory.int(at + 116), length = try directory.int(at + 120)
        guard length <= sectors.count, try directory.int(at + 124) == 0 else { throw MapError.invalidFile }
        if length >= 4096 {
            return try Self.chain(first, in: sectors, using: fat, width: size).slice(0, length).bytes
        }
        let storeLength = try directory.int(120)
        let store = try Self.chain(directory.int(116), in: sectors, using: fat, width: size).slice(0, storeLength)
        let mini = try Self.chain(miniStart, in: sectors, using: fat, width: size)
        guard mini.count == miniCount * size else { throw MapError.invalidFile }
        var table = [Int]()
        for offset in stride(from: 0, to: mini.count, by: 4) { table.append(try mini.int(offset)) }
        return try Self.chain(first, in: store, using: table, width: 64).slice(0, length).bytes
    }

    package func read(_ names: Set<String>) throws -> Data {
        for at in stride(from: 128, to: directory.count, by: 128) where try directory.byte(at + 66) == 2 {
            let length = try directory.word(at + 64)
            guard length >= 2, length <= 64, length.isMultiple(of: 2) else { throw MapError.invalidFile }
            let name = try directory.string(at, length: length / 2 - 1, wide: true)
            if names.contains(name) { return try stream(at) }
        }
        throw MapError.unsupportedVersion
    }
}
