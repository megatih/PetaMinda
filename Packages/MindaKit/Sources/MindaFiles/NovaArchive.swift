import Foundation
import MindaCore

/// NovaMind's tar container is only a source of in-memory records.
/// No member grants access to an external file or a destination on disk.
enum NovaArchive {
    static func contents(_ data: Data, limit: Int = MapArchive.maximumSize) throws -> [String: Data] {
        guard data.count <= MapArchive.maximumSize, limit >= 512, limit <= MapArchive.maximumSize else {
            throw MapError.limitExceeded
        }
        let bytes = try Gzip.decoded(data, limit: limit)
        var files = [String: Data]()
        var names = Set<String>()
        var cursor = 0
        while cursor <= bytes.count - 512 {
            try Task.checkCancellation()
            let header = bytes[cursor..<(cursor + 512)]
            if header.allSatisfy({ $0 == 0 }) {
                guard bytes.count - cursor >= 1024, bytes[cursor...].allSatisfy({ $0 == 0 }) else {
                    throw MapError.invalidFile
                }
                return files
            }
            func string(_ start: Int, _ length: Int) throws -> String {
                let range = header[(cursor + start)..<(cursor + start + length)].prefix(while: { $0 != 0 })
                guard let text = String(data: range, encoding: .utf8) else { throw MapError.invalidFile }
                return text
            }
            func octal(_ start: Int, _ length: Int) throws -> Int {
                let text = try string(start, length).trimmingCharacters(in: .whitespaces)
                guard let value = Int(text, radix: 8), value >= 0 else { throw MapError.invalidFile }
                return value
            }
            let expected = try octal(148, 8)
            var sum = 0
            for i in 0..<512 { sum += (148..<156).contains(i) ? 32 : Int(header[cursor + i]) }
            guard expected == sum else { throw MapError.invalidFile }
            let count = try octal(124, 12)
            let type = header[cursor + 156]
            let prefix = try string(345, 155)
            var path = try (prefix.isEmpty ? "" : prefix + "/") + string(0, 100)
            if path.hasPrefix("./") { path.removeFirst(2) }
            cursor += 512
            guard count <= bytes.count - cursor else { throw MapError.invalidFile }
            switch type {
            case 53:
                if path.hasSuffix("/") { path.removeLast() }
                guard count == 0, path.isEmpty || ArchivePath.valid(path) else { throw MapError.invalidFile }
            case 0, 48:
                guard ArchivePath.valid(path), names.insert(path.lowercased()).inserted else {
                    throw MapError.invalidFile
                }
                guard names.count <= 16_384 else { throw MapError.limitExceeded }
                files[path] = Data(bytes[cursor..<(cursor + count)])
            default: throw MapError.unsupportedVersion
            }
            cursor += ((count + 511) / 512) * 512
        }
        throw MapError.invalidFile
    }
}
