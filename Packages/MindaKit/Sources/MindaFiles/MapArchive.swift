import Foundation
import MindaCore
import ZIPFoundation

/// The importer never extracts archive paths to disk. Each expansion has its own byte budget.
public enum MapArchive {
    public static let maximumSize = 512 * 1024 * 1024

    public static func unpack(_ data: Data, limit: Int = maximumSize) throws -> [String: Data] {
        guard data.count <= limit else { throw MapError.limitExceeded }
        guard let archive = try? Archive(data: data, accessMode: .read, pathEncoding: nil) else {
            throw MapError.invalidFile
        }
        var content: [String: Data] = [:]
        var names = Set<String>()
        var remaining = limit
        for entry in archive {
            try Task.checkCancellation()
            if entry.type == .directory { continue }
            let name = entry.path
            guard entry.type == .file, ArchivePath.valid(name), names.insert(name.lowercased()).inserted else {
                throw MapError.invalidFile
            }
            guard names.count <= 16_384, entry.uncompressedSize <= UInt64(remaining) else {
                throw MapError.limitExceeded
            }
            var bytes = Data()
            let checksum = try archive.extract(entry) { chunk in
                guard chunk.count <= remaining else { throw MapError.limitExceeded }
                remaining -= chunk.count
                bytes.append(chunk)
            }
            guard checksum == entry.checksum, bytes.count == entry.uncompressedSize else {
                throw MapError.invalidFile
            }
            content[name] = bytes
        }
        return content
    }

    public static func pack(_ entries: [String: Data]) throws -> Data {
        try pack(entries, storedFirst: nil)
    }

    static func pack(_ entries: [String: Data], storedFirst: String?) throws -> Data {
        let archive = try Archive(accessMode: .create)
        var remaining = maximumSize
        var names = Set<String>()
        var order = entries.keys.sorted()
        if let storedFirst {
            guard let index = order.firstIndex(of: storedFirst) else { throw MapError.invalidFile }
            order.remove(at: index)
            order.insert(storedFirst, at: 0)
        }
        for path in order {
            try Task.checkCancellation()
            guard ArchivePath.valid(path), let content = entries[path], names.insert(path.lowercased()).inserted
            else {
                throw MapError.invalidFile
            }
            remaining -= content.count
            guard remaining >= 0, names.count <= 16_384 else { throw MapError.limitExceeded }
            try archive.addEntry(
                with: path, type: .file, uncompressedSize: Int64(content.count),
                compressionMethod: content.isEmpty || path == storedFirst ? .none : .deflate
            ) { start, size in
                let offset = Int(start)
                return content.subdata(in: offset..<min(content.count, offset + size))
            }
        }
        guard let result = archive.data else { throw MapError.invalidFile }
        return result
    }
}
