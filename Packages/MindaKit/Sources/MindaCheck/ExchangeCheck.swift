import Foundation
import CoreGraphics
import MindaCore
import MindaFiles
import MindaRender

/// Use an explicit output folder. A copy can contain private author media.
func checkCopies(originals: URL, output: URL) throws {
    let manager = FileManager.default
    guard !manager.fileExists(atPath: output.path) else { throw CheckFailure("Use a new output folder.") }
    try manager.createDirectory(at: output, withIntermediateDirectories: true)
    let collections = try manager.contentsOfDirectory(at: originals, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension.lowercased() == "imtx" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    guard !collections.isEmpty else { throw CheckFailure("No template collections found.") }
    var count = 0, errors = 0
    for (group, url) in collections.enumerated() {
        let templates = try IMXReader.collection(Data(contentsOf: url))
        var catalog = [CatalogCopy]()
        for template in templates {
            try Task.checkCancellation()
            count += 1
            let stem = String(format: "%03d", count)
            do {
                try autoreleasepool {
                    let file = try IMXReader.read(template.data)
                    let copy = try IMXWriter.write(file) { try MapPreview($0).png() }
                    try copy.data.write(to: output.appending(path: stem + ".imx"), options: .withoutOverwriting)
                    let stored = try IMXReader.read(copy.data)
                    var defects = [String]()
                    if stored.map.ideas != file.map.ideas {
                        let pairs = zip(stored.map.ideas, file.map.ideas)
                        for (item, original) in pairs where item != original {
                            let a =
                                try JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as? NSDictionary
                            let b =
                                try JSONSerialization.jsonObject(with: JSONEncoder().encode(original))
                                as? NSDictionary
                            let keys = Set((a?.allKeys as? [String] ?? []) + (b?.allKeys as? [String] ?? []))
                            let changed = keys.filter { !((a?[$0] as? NSObject)?.isEqual(b?[$0]) ?? false) }
                                .sorted()
                            defects.append("idea \(item.kind.rawValue) \(changed)")
                            break
                        }
                    }
                    if stored.map.connections != file.map.connections { defects.append("connections") }
                    if stored.map.pictures != file.map.pictures { defects.append("pictures") }
                    if stored.map.theme != file.map.theme { defects.append("theme") }
                    if stored.map.metadata != file.map.metadata { defects.append("metadata") }
                    if stored.map.presentationDefaults != file.map.presentationDefaults {
                        defects.append("presentation")
                    }
                    if file.resources.filter({ $0.key.hasPrefix("data/") })
                        != stored.resources.filter({ $0.key.hasPrefix("data/") })
                    {
                        defects.append("media")
                    }
                    let png = try MapArchive.unpack(copy.data)["thumbnail.png"]
                    if try MapPreview(file).png() != png || MapPreview(stored).png() != png {
                        defects.append("pixels")
                    }
                    guard let root = try file.map.index().roots.first else { throw MapError.invalidGraph }
                    var change = file
                    try change.map.modify(root) { idea in
                        idea.title = "Review & 更新 \(count)"; idea.richTitle = nil; idea.labelRuns = nil
                    }
                    let child = try change.map.add(to: root, title: "Check 新")
                    let revised = try IMXWriter.write(change) { try MapPreview($0).png() }
                    try revised.data.write(
                        to: output.appending(path: "edited-" + stem + ".imx"), options: .withoutOverwriting)
                    let reopened = try IMXReader.read(revised.data)
                    if reopened.map.idea(root)?.title != "Review & 更新 \(count)"
                        || reopened.map.idea(child)?.parent != root
                        || reopened.map.idea(child)?.title != "Check 新"
                        || reopened.map.ideas.count != file.map.ideas.count + 1
                    {
                        defects.append("edit")
                    }
                    if !defects.isEmpty { throw CheckFailure(defects.joined(separator: ", ")) }
                    catalog.append(CatalogCopy(title: "Example " + stem, category: "Samples", map: copy))
                }
            } catch {
                print("\(stem) \(error)")
                errors += 1
            }
        }
        if catalog.count == templates.count {
            let archive = try IMXWriter.collection(catalog)
            let entries = try IMXReader.collection(archive.data)
            guard entries.map(\.data) == catalog.map(\.map.data) else { throw CheckFailure("Collection mismatch") }
            try archive.data.write(
                to: output.appending(path: "Collection-\(group+1).imtx"), options: .withoutOverwriting)
        }
    }
    print("\(count-errors) of \(count) unchanged, edited and previewed")
    if errors > 0 { throw CheckFailure("Reopen failures: \(errors)") }
}
