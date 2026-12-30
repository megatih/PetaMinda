import Foundation
import MindaCore
import MindaFiles

nonisolated enum PackFiles {
    static func output(_ file: MapFile, links: [UUID: URL]) throws -> ExchangeFile {
        var sources = [UUID: MapLink.Kind]()
        for idea in file.map.ideas {
            for link in idea.content.links {
                if let id = link.localID {
                    if let value = sources[id], value != link.kind { throw MapError.invalidFile }
                    sources[id] = link.kind
                }
            }
        }
        var included = [UUID: PackItem]()
        var remaining = MapArchive.maximumSize
        for (id, url) in links {
            try Task.checkCancellation()
            guard url.isFileURL, let type = sources[id] else { throw MapError.missingResource }
            let item: PackItem
            if type == .child {
                item = try LocalFiles.access(url) {
                    guard url.pathExtension.lowercased() == MindaFormat.fileExtension else {
                        throw MapError.invalidFile
                    }
                    let info = try url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                    guard info.isDirectory == true, info.isSymbolicLink != true else { throw MapError.invalidFile }
                    let child = try NativePackage.open(url)
                    let pack = try TravelPack.write(child)
                    let name = MapOutput.safeTitle(url.deletingPathExtension().lastPathComponent) + ".petapack"
                    return PackItem(name: name, data: pack.data)
                }
            } else {
                let data = try LocalFiles.bytes(at: url, limit: min(remaining, MapFile.attachmentLimit))
                item = PackItem(name: url.lastPathComponent, data: data)
            }
            remaining -= item.data.count
            guard remaining >= 0, item.data.count <= MapFile.attachmentLimit else { throw MapError.limitExceeded }
            included[id] = item
        }
        return try TravelPack.write(file, including: included)
    }
}

struct ArchiveList {
    struct File: Identifiable {
        let id: UUID
        let link: MapLink
        let owner: String
    }
    let recordings: [File]
    let local: [File]
    init(_ file: MapFile) {
        var audio = [File](), links = [File]()
        var seen = Set<UUID>()
        for idea in file.map.ideas {
            let name = idea.title.isEmpty ? "Untitled" : idea.title
            for link in idea.content.links {
                if link.kind == .audio { audio.append(File(id: link.id, link: link, owner: name)) }
                if let id = link.localID, seen.insert(id).inserted {
                    links.append(File(id: id, link: link, owner: name))
                }
            }
        }
        recordings = audio; local = links
    }
}
