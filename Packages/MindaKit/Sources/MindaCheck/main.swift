import Foundation
import CoreGraphics
import MindaCore
import MindaFiles
import MindaRender

struct CheckFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

struct Record: Codable {
    var path: String
    var version: String
    var cells: Int
    var branches: Int
    var assets: Int
    var links: Int
    var pictures: Int
    var icons: Int
    var frame: CGRect
    var render: String?
}

func verify(_ original: Data, path: String, output: URL?, serial: Int) throws -> Record {
    var members = try MapArchive.unpack(original)
    let file = try IMXReader.read(original)
    let map = file.map
    let index = try map.index()
    let thumbnail = members.removeValue(forKey: "thumbnail.png")
    guard members == file.resources else { throw CheckFailure("Resources changed") }
    let stripped = try IMXReader.read(MapArchive.pack(members))
    var strippedGraph = stripped.map
    strippedGraph.id = map.id
    guard strippedGraph == map else { throw CheckFailure("Preview affected import") }

    let root = index.roots[0]
    let changed = try file.edited { next in
        try next.map.modify(root) { $0.title += " · 編集" }
    }
    guard changed.map.idea(root)?.title != map.idea(root)?.title,
        try NativePackage.decode(NativePackage.encode(changed)) == changed,
        try NativePackage.decode(NativePackage.encode(file)) == file
    else {
        throw CheckFailure("Native round trip failed")
    }
    let edges = map.ideas.compactMap(\.incomingID).count
    let scene = try MapScene(stripped)
    guard scene.unresolvedImages.isEmpty, scene.regions.count == index.visible.count else {
        throw CheckFailure("Missing images or hit regions")
    }
    var render: String?
    if let output {
        // The reference image determines only the comparison surface's dimensions.
        var size = CGSize(width: 1200, height: 800)
        if let thumbnail, let reference = MapImage.decode(thumbnail) {
            size = CGSize(width: reference.width, height: reference.height)
        }
        let padding: CGFloat = map.metadata["model"] == "5.1.0" ? 5 : 11
        let png = try scene.png(size: size, padding: padding)
        guard try MapScene(file).png(size: size, padding: padding) == png else {
            throw CheckFailure("Changing the supplied preview altered drawing")
        }
        let name = String(format: "%03d.png", serial)
        try png.write(to: output.appending(path: name), options: .atomic)
        render = name
    }
    return Record(
        path: path, version: map.metadata["model"] ?? "unknown",
        cells: map.ideas.count + edges + map.containerIDs.count + map.connections.count + map.pictures.count,
        branches: edges, assets: members.keys.filter { $0.hasPrefix("data/") }.count,
        links: map.connections.count, pictures: map.pictures.count,
        icons: map.ideas.reduce(0) { $0 + $1.icons.count }, frame: scene.bounds, render: render)
}

func check(_ args: [String]) throws {
    guard let directory = args.first else {
        throw CheckFailure("Usage: minda-check <directory-with-imtx-or-imx> [output]")
    }
    let base = URL(filePath: directory, directoryHint: .isDirectory)
    let output = args.count > 1 ? URL(filePath: args[1], directoryHint: .isDirectory) : nil
    if let output {
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    }
    let urls = try FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)
        .filter { ImportFormat(pathExtension: $0.pathExtension) != nil }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
    var results: [Record] = []
    var errors = 0
    for url in urls {
        let source = try Data(contentsOf: url)
        let maps: [(String, Data)]
        if url.pathExtension.lowercased() == "imtx" {
            maps = try IMXReader.collection(source).map { (url.lastPathComponent + "/" + $0.id, $0.data) }
        } else {
            maps = [(url.lastPathComponent, source)]
        }
        for (path, bytes) in maps {
            do {
                let record = try autoreleasepool {
                    try verify(bytes, path: path, output: output, serial: results.count + 1)
                }
                results.append(record)
            } catch {
                errors += 1
                print("Failed \(path) · \(error)")
            }
        }
    }
    if let output {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(results).write(to: output.appending(path: "results.json"), options: .atomic)
    }
    func total(_ key: KeyPath<Record, Int>) -> Int { results.reduce(0) { $0 + $1[keyPath: key] } }
    print(
        "\(results.count) passed, \(errors) failed · \(total(\.cells)) cells · \(total(\.branches)) branches · \(total(\.assets)) embedded resources · \(total(\.links)) links · \(total(\.icons)) icons"
    )
    guard !results.isEmpty, errors == 0 else { throw CheckFailure("Corpus validation failed") }
}

do { try check(Array(CommandLine.arguments.dropFirst())) } catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
