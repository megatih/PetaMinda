import Foundation
import MindaCore

/// Small little-endian record builder. The caller checks the size of a
/// variable field before encoding it in a narrower record.
struct OfficeBytes {
    var data = Data()
    var count: Int { data.count }
    mutating func u8(_ v: Int) { data.append(UInt8(truncatingIfNeeded: v)) }
    mutating func u16(_ v: Int) { append(UInt16(truncatingIfNeeded: v)) }
    mutating func u32(_ v: Int) { append(UInt32(truncatingIfNeeded: v)) }
    mutating func f64(_ value: Double) { append(value.bitPattern) }
    mutating func bytes(_ bytes: Data) { data.append(bytes) }
    mutating func zeros(_ count: Int) { if count > 0 { data.append(Data(count: count)) } }
    mutating func text(_ value: String) {
        data.append(contentsOf: value.utf16.flatMap { [UInt8(truncatingIfNeeded: $0), UInt8($0 >> 8)] })
    }
    mutating func patch32(at index: Int, with number: Int) {
        var value = UInt32(truncatingIfNeeded: number).littleEndian
        withUnsafeBytes(of: &value) { data.replaceSubrange(index..<index + 4, with: $0) }
    }
    private mutating func append<T: FixedWidthInteger>(_ value: T) {
        var v = value.littleEndian
        withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
    }
}

/// Version 3 compound documents. One directory sector is enough for an
/// Excel workbook or a presentation with its current user and pictures.
/// Allocate ordinary and small streams separately, then write the tables.
enum CompoundWriter {
    private static let free = 0xffff_ffff, end = 0xffff_fffe, fat = 0xffff_fffd, difat = 0xffff_fffc
    private struct Sectors {
        let width: Int
        var content = OfficeBytes()
        var links = [Int]()
        mutating func store(_ data: Data) -> Int {
            if data.isEmpty { return end }
            let start = links.count
            let length = (data.count + width - 1) / width
            content.bytes(data)
            content.zeros(length * width - data.count)
            for i in 1..<length { links.append(start + i) }
            links.append(end)
            return start
        }
        func table() -> Data {
            var bytes = OfficeBytes()
            for v in links { bytes.u32(v) }
            while bytes.count % 512 != 0 { bytes.u32(free) }
            return bytes.data
        }
    }

    static func encode(_ streams: [String: Data]) throws -> Data {
        let names = streams.keys.sorted { ($0.utf16.count, $0.uppercased()) < ($1.utf16.count, $1.uppercased()) }
        guard (1...3).contains(names.count), Set(names.map { $0.uppercased() }).count == names.count,
            names.allSatisfy({ name in
                (1...31).contains(name.utf8.count) && name.utf8.allSatisfy { (32...126).contains($0) }
                    && !name.contains(where: { "/\\:!".contains($0) })
            })
        else { throw MapError.invalidFile }
        guard streams.values.reduce(0, { $0 + $1.count }) <= 256 * 1024 * 1024 else {
            throw MapError.limitExceeded
        }
        var normal = Sectors(width: 512)
        var mini = Sectors(width: 64)
        var positions = [Int]()
        for name in names {
            try Task.checkCancellation()
            let data = streams[name] ?? Data()
            positions.append(data.count < 4096 ? mini.store(data) : normal.store(data))
        }
        let miniStream = normal.store(mini.content.data)
        let miniFAT = mini.table()
        let miniFirst = normal.store(miniFAT)
        let branch = names.count > 1 ? 2 : 1
        var directory = OfficeBytes()
        func entry(
            _ name: String, root: Bool = false, left: Int = free, right: Int = free, first: Int, length: Int,
            red: Bool = false
        ) {
            directory.text(name)
            directory.zeros(64 - 2 * name.utf16.count)
            directory.u16(2 * name.utf16.count + 2)
            directory.u8(root ? 5 : 2)
            directory.u8(red ? 0 : 1)
            directory.u32(left); directory.u32(right); directory.u32(root ? branch : free)
            directory.zeros(36)
            directory.u32(first); directory.u32(length); directory.u32(0)
        }
        entry("Root Entry", root: true, first: miniStream, length: mini.content.count)
        for (i, name) in names.enumerated() {
            entry(
                name, left: i == 1 ? 1 : free, right: i == 1 && names.count == 3 ? 3 : free,
                first: positions[i], length: streams[name]?.count ?? 0, red: names.count == 2 && i == 0)
        }
        let firstDirectory = normal.store(directory.data)
        let firstFAT = normal.links.count
        var fatCount = 0, difatCount = 0
        while true {
            let required = (firstFAT + fatCount + difatCount + 127) / 128
            if required == fatCount { break }
            fatCount = required
            difatCount = (max(0, fatCount - 109) + 126) / 127
        }
        let firstDIFAT = firstFAT + fatCount
        normal.links.append(contentsOf: repeatElement(fat, count: fatCount))
        normal.links.append(contentsOf: repeatElement(difat, count: difatCount))
        var output = OfficeBytes()
        output.bytes(Data([0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1]))
        output.zeros(16)
        output.u16(0x3e); output.u16(3); output.u16(0xfffe)
        output.u16(9); output.u16(6); output.zeros(10)
        output.u32(fatCount); output.u32(firstDirectory); output.u32(0)
        output.u32(4096); output.u32(miniFirst); output.u32(miniFAT.count / 512)
        output.u32(difatCount > 0 ? firstDIFAT : end); output.u32(difatCount)
        for i in 0..<109 { output.u32(i < fatCount ? firstFAT + i : free) }
        output.bytes(normal.content.data)
        output.bytes(normal.table())
        for page in 0..<difatCount {
            for i in 0..<127 {
                let index = 109 + page * 127 + i
                output.u32(index < fatCount ? firstFAT + index : free)
            }
            output.u32(page + 1 < difatCount ? firstDIFAT + page + 1 : end)
        }
        try Task.checkCancellation()
        return output.data
    }
}
