import Foundation
import MindaCore

extension OutlineAssembly {
    func readMeister(_ archive: OutlineContainer, table: inout LegacyRecords) throws {
        typealias Record = [String: Any]
        let data = try archive.document(
            "map.json", "mind.json", "content.json", "mindmap.json", "data.json", "map.mind", "map")
        guard data.count <= 64 * 1024 * 1024 else { throw MapError.limitExceeded }
        guard let source = try JSONSerialization.jsonObject(with: data) as? Record else {
            throw MapError.invalidFile
        }
        let map = source["map"] as? Record ?? source
        func value(_ object: Record, _ keys: String...) -> String? {
            for key in keys {
                if let string = object[key] as? String { return string }
                if let number = object[key] as? NSNumber { return number.stringValue }
            }
            return nil
        }
        func read(_ row: Record, parent: String?, level: Int) throws {
            guard level < 80 else { throw MapError.limitExceeded }
            var item = OutlineTopic(
                value(row, "title", "name", "text", "label") ?? "", key: value(row, "id", "idea_id", "uuid"))
            item.note = value(row, "note", "notes", "description")
            item.folded = row["collapsed"] as? Bool ?? false
            if let url = value(row, "url", "link", "href") ?? (row["link"] as? Record)?["url"] as? String {
                item.links = [url]
            }
            let member = value(row, "image", "image_path") ?? (row["image"] as? Record)?["path"] as? String
            item.picture = image(member, in: archive)
            let key = try table.append(
                item, parent: value(row, "parent_id", "parentId") ?? parent,
                order: value(row, "order", "rank", "index").flatMap(Int.init))
            if let elements = row["children"] ?? row["ideas"] {
                guard let children = elements as? [Record] else { throw MapError.invalidFile }
                for child in children { try read(child, parent: key, level: level + 1) }
            }
        }
        if let item = (map["root"] ?? map["rootIdea"] ?? map["root_idea"] ?? map["idea"]) as? Record {
            try read(item, parent: nil, level: 0)
        } else if let topics = map["ideas"] as? [Record] {
            for item in topics { try read(item, parent: nil, level: 0) }
        } else if map["children"] != nil {
            try read(map, parent: nil, level: 0)
        } else {
            throw MapError.unsupportedVersion
        }
        let connections = (map["connections"] ?? map["relationships"]) as? [Record] ?? []
        for record in connections {
            table.arrows.append(
                (
                    value(record, "from", "source", "source_id", "from_id"),
                    value(record, "to", "target", "target_id", "to_id"), value(record, "title", "label") ?? ""
                ))
        }
    }
}
