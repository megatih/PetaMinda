import Foundation
import MindaCore
import MindaRender

public struct PackItem: Sendable {
    public let name: String
    public let data: Data
    public init(name: String, data: Data) { self.name = name; self.data = data }
}

/// A portable copy is a ZIP of one native package with a closed set of
/// resource references. All input is resolved in memory. An archive key
/// is never passed to the host as a destination path.
public enum TravelPack {
    private static let folder = "Map.petaminda/"
    public static func write(_ original: MapFile, including items: [UUID: PackItem] = [:]) throws -> ExchangeFile {
        try Task.checkCancellation()
        try original.validate()
        var file = original
        let live = file.referencedKeys
        file.resources = file.resources.filter { live.contains($0.key) }
        file.map.artworkCredits = file.map.artworkCredits.filter { live.contains($0.key) }
        var notices = Set<ExchangeNotice>()
        var inserted = [UUID: String]()
        var remaining = MapArchive.maximumSize - file.resources.values.reduce(0) { $0 + $1.count }
        guard remaining >= 0 else { throw MapError.limitExceeded }
        for i in file.map.ideas.indices {
            try Task.checkCancellation()
            var links = file.map.ideas[i].content.links
            if links.isEmpty { continue }
            for j in links.indices {
                let kind = links[j].kind
                guard kind == .file || kind == .child || kind == .unresolved else { continue }
                let id = links[j].localID
                links[j].localID = nil
                links[j].address = ""
                if let id, let item = items[id] {
                    guard MapLink.safe(item.name) else { throw MapError.invalidFile }
                    let resource: String
                    if let key = inserted[id] {
                        resource = key
                    } else {
                        guard item.data.count <= MapFile.attachmentLimit else { throw MapError.limitExceeded }
                        resource = file.mediaKey(for: item.data)
                        if file.resources[resource] == nil {
                            remaining -= item.data.count
                            guard remaining >= 0 else { throw MapError.limitExceeded }
                            file.resources[resource] = item.data
                        }
                        inserted[id] = resource
                    }
                    links[j].kind = .attachment
                    links[j].resourceKey = resource
                    links[j].name = item.name
                    notices.insert(.included)
                } else {
                    links[j].kind = .unresolved
                    if !MapLink.safe(links[j].name) { links[j].name = "Missing file" }
                    notices.insert(.disconnected)
                }
            }
            file.map.ideas[i].content.links = links
        }
        guard inserted.count == items.count else { throw MapError.missingResource }
        return ExchangeFile(data: try archive(file), notices: notices)
    }

    private static func archive(_ file: MapFile) throws -> Data {
        let preview = try MapPreview(file, longestSide: 1400).png()
        let package = try NativePackage.encode(file, preview: preview)
        guard let children = package.fileWrappers, let resources = children["Resources"]?.fileWrappers else {
            throw MapError.invalidFile
        }
        var entries = [String: Data]()
        for name in ["Map.json", "Manifest.json", "Preview.png"] {
            guard let data = children[name]?.regularFileContents else { throw MapError.invalidFile }
            entries[folder + name] = data
        }
        for (key, item) in resources {
            guard let data = item.regularFileContents else { throw MapError.invalidFile }
            entries[folder + "Resources/" + key] = data
        }
        return try MapArchive.pack(entries)
    }

    public static func read(_ data: Data) throws -> MapFile {
        try Task.checkCancellation()
        let entries = try MapArchive.unpack(data)
        var resources = [String: FileWrapper]()
        var children = [String: FileWrapper]()
        for (path, bytes) in entries {
            guard path.hasPrefix(folder) else { throw MapError.invalidFile }
            let name = String(path.dropFirst(folder.count))
            let wrapper = FileWrapper(regularFileWithContents: bytes)
            if ["Map.json", "Manifest.json", "Preview.png"].contains(name) {
                children[name] = wrapper
            } else {
                guard name.hasPrefix("Resources/"), let index = Int(name.dropFirst("Resources/".count)),
                    index >= 0, index < 16_384, name == "Resources/\(index)"
                else { throw MapError.invalidFile }
                resources[String(index)] = wrapper
            }
        }
        children["Resources"] = FileWrapper(directoryWithFileWrappers: resources)
        try Task.checkCancellation()
        let file = try NativePackage.decode(FileWrapper(directoryWithFileWrappers: children))
        guard Set(file.resources.keys) == file.referencedKeys,
            file.map.ideas.allSatisfy({ $0.content.links.allSatisfy { $0.localID == nil } })
        else { throw MapError.invalidFile }
        return file
    }
}
