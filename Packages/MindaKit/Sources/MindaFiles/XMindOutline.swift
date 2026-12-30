import Foundation
import MindaCore

extension OutlineAssembly {
    func xmind(_ archive: OutlineContainer) throws {
        warnings.insert(.arranged)
        if let json = archive["content.json"] { try xmindJSON(json, in: archive); return }
        let root = try XMLTree.read(archive.document("content.xml"))
        guard root.local == "xmap-content" else { throw MapError.invalidFile }
        for (i, sheet) in root.parts("sheet").enumerated() {
            func key(_ id: String?) -> String? { id.map { "\(i)/" + $0 } }
            func visit(_ node: XMLTree, under parent: Int?) throws -> Int {
                var item = OutlineTopic(node.part("title")?.plainText() ?? "", key: key(node.field("id")))
                item.folded = node.field("branch") == "folded"
                item.note = node.part("notes", "plain")?.text ?? node.part("notes", "html")?.plainText()
                if let value = node.field("href") { item.links = [value] }
                item.picture = image(node.part("img")?.field("src"), in: archive)
                let current = try add(item, under: parent)
                var attached = [Int]()
                for list in node.part("children")?.parts("topics") ?? [] {
                    for topic in list.parts("topic") {
                        let item = try visit(topic, under: current)
                        if (list.field("type") ?? "attached") == "attached" { attached.append(item) }
                    }
                }
                for group in node.part("boundaries")?.parts("boundary") ?? [] {
                    try enclose(attached, range: group.field("range"), title: group.part("title")?.plainText())
                }
                return current
            }
            guard let top = sheet.part("topic") else { throw MapError.invalidFile }
            _ = try visit(top, under: nil)
            for line in sheet.part("relationships")?.parts("relationship") ?? [] {
                connect(key(line.field("end1")), key(line.field("end2")), title: line.part("title")?.text ?? "")
            }
        }
    }

    private func xmindJSON(_ source: Data, in archive: OutlineContainer) throws {
        guard source.count <= 64 * 1024 * 1024 else { throw MapError.limitExceeded }
        typealias Object = [String: Any]
        guard let pages = try JSONSerialization.jsonObject(with: source) as? [Object] else {
            throw MapError.invalidFile
        }
        for (i, page) in pages.enumerated() {
            func key(_ id: Any?) -> String? { (id as? String).map { "\(i)/" + $0 } }
            func visit(_ node: Object, under parent: Int?, depth: Int) throws -> Int {
                guard depth <= 80 else { throw MapError.limitExceeded }
                var item = OutlineTopic(node["title"] as? String ?? "", key: key(node["id"]))
                item.folded = node["branch"] as? String == "folded"
                if let notes = node["notes"] as? Object, let plain = notes["plain"] as? Object {
                    item.note = plain["content"] as? String
                }
                if let value = node["href"] as? String { item.links = [value] }
                if let art = node["image"] as? Object { item.picture = image(art["src"] as? String, in: archive) }
                let current = try add(item, under: parent)
                var attached = [Int]()
                if let raw = node["children"] {
                    guard let groups = raw as? Object else { throw MapError.invalidFile }
                    for name in ["attached", "detached", "summary", "callout"] {
                        guard let members = groups[name] else { continue }
                        guard let children = members as? [Object] else { throw MapError.invalidFile }
                        for child in children {
                            let item = try visit(child, under: current, depth: depth + 1)
                            if name == "attached" { attached.append(item) }
                        }
                    }
                    if !Set(groups.keys).isSubset(of: ["attached", "detached", "summary", "callout"]) {
                        warnings.insert(.incomplete)
                    }
                }
                if let raw = node["boundaries"] {
                    if let groups = raw as? [Object] {
                        for group in groups {
                            try enclose(
                                attached, range: group["range"] as? String, title: group["title"] as? String)
                        }
                    } else {
                        warnings.insert(.incomplete)
                    }
                }
                return current
            }
            guard let topic = page["rootTopic"] as? Object else { throw MapError.invalidFile }
            _ = try visit(topic, under: nil, depth: 0)
            for line in page["relationships"] as? [Object] ?? [] {
                connect(key(line["end1Id"]), key(line["end2Id"]), title: line["title"] as? String ?? "")
            }
        }
    }
}
