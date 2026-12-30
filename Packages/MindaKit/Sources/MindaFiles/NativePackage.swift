import CryptoKit
import Foundation
import MindaCore

public enum NativePackage {
    private struct Manifest: Codable {
        var version: Int
        var graph: Entry
        var resources: [Entry]
    }

    private struct Entry: Codable {
        let key: String
        let count: Int
        let digest: Data

        init(_ key: String, _ data: Data) {
            self.key = key
            count = data.count
            digest = Data(SHA256.hash(data: data))
        }

        func verify(_ data: Data) throws {
            guard count == data.count, digest == Data(SHA256.hash(data: data)) else {
                throw MapError.invalidFile
            }
        }
    }

    private static let graphLimit = 128 * 1024 * 1024
    private static let totalLimit = 512 * 1024 * 1024
    private static let manifestLimit = 8 * 1024 * 1024

    public static func encode(_ file: MapFile, preview: Data? = nil) throws -> FileWrapper {
        try file.validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let graph = try encoder.encode(file.map)
        guard graph.count <= graphLimit, file.resources.count <= 16_384 else { throw MapError.limitExceeded }
        var meta = Manifest(version: MindaFormat.version, graph: Entry("Map.json", graph), resources: [])
        var assets: [String: FileWrapper] = [:]
        var sum = graph.count
        for (offset, key) in file.resources.keys.sorted().enumerated() {
            guard ArchivePath.valid(key), let data = file.resources[key] else { throw MapError.invalidFile }
            sum += data.count
            guard sum <= totalLimit else { throw MapError.limitExceeded }
            meta.resources.append(Entry(key, data))
            assets[String(offset)] = FileWrapper(regularFileWithContents: data)
        }
        let manifest = try encoder.encode(meta)
        guard manifest.count <= manifestLimit else { throw MapError.limitExceeded }
        var children = [
            "Manifest.json": FileWrapper(regularFileWithContents: manifest),
            "Map.json": FileWrapper(regularFileWithContents: graph),
            "Resources": FileWrapper(directoryWithFileWrappers: assets),
        ]
        if let preview { children["Preview.png"] = FileWrapper(regularFileWithContents: preview) }
        return FileWrapper(directoryWithFileWrappers: children)
    }

    public static func decode(_ package: FileWrapper) throws -> MapFile {
        func data(_ wrapper: FileWrapper?, limit: Int) throws -> Data {
            guard let wrapper, wrapper.isRegularFile, let contents = wrapper.regularFileContents else {
                throw MapError.invalidFile
            }
            guard contents.count <= limit else { throw MapError.limitExceeded }
            return contents
        }
        guard package.isDirectory, let children = package.fileWrappers,
            let folder = children["Resources"], folder.isDirectory, let assets = folder.fileWrappers
        else {
            throw MapError.invalidFile
        }
        let decoder = JSONDecoder()
        let raw = try data(children["Manifest.json"], limit: manifestLimit)
        guard let meta = try? decoder.decode(Manifest.self, from: raw), meta.graph.key == "Map.json",
            meta.resources.count <= 16_384, assets.count == meta.resources.count
        else { throw MapError.invalidFile }
        guard MindaFormat.supports(meta.version) else { throw MapError.unsupportedVersion }
        let graph = try data(children["Map.json"], limit: graphLimit)
        try meta.graph.verify(graph)
        guard let map = try? decoder.decode(MindMap.self, from: graph) else { throw MapError.invalidFile }
        var file = MapFile(map: map)
        var limit = totalLimit - graph.count
        for (i, entry) in meta.resources.enumerated() {
            guard ArchivePath.valid(entry.key), file.resources[entry.key] == nil else {
                throw MapError.invalidFile
            }
            let contents = try data(assets[String(i)], limit: limit)
            try entry.verify(contents)
            limit -= contents.count
            file.resources[entry.key] = contents
        }
        try file.validate()
        return file
    }

    public static func open(_ url: URL) throws -> MapFile {
        try decode(FileWrapper(url: url, options: []))
    }

    public static func write(_ file: MapFile, to url: URL, preview: Data? = nil) throws {
        try encode(file, preview: preview).write(to: url, options: .atomic, originalContentsURL: nil)
    }
}

enum ArchivePath {
    static func valid(_ key: String) -> Bool {
        guard key.utf8.count <= 1024, !key.contains("\\"), !key.contains(":"), !key.contains("\0") else {
            return false
        }
        let parts = key.split(separator: "/", omittingEmptySubsequences: false)
        return !parts.isEmpty && parts.allSatisfy { !$0.isEmpty && $0 != ".." && $0 != "." }
    }
}
