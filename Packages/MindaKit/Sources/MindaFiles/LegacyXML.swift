import Foundation
import MindaCore

extension OutlineAssembly {
    func readTopics(_ root: XMLTree, archive: OutlineContainer, family: OutlineFormat, table: inout LegacyRecords)
        throws
    {
        let containers: Set<String> = [
            "mindmapdata", "imindmapexport", "imindmapdata", "mindmap_export", "mind_map_export", "document",
            "export", "map", "maps", "mindmap", "mindmaps", "mind_map", "imindmap", "mindgenius",
            "mindmapdocument", "imindq", "ithoughts", "conceptdraw", "cdmap", "cdmm", "content", "sheets", "sheet",
            "pages", "page",
            "branches", "topics", "maintopics", "subtopics", "children", "subbranches", "root", "nodes", "ideas",
            "data",
            "relationships", "arrows", "links", "relationships_arrows", "relationship_arrows", "objects", "items",
        ]
        let records: Set<String> = [
            "branch", "node", "rootnode", "topic", "roottopic", "maintopic", "subtopic", "centraltopic", "idea",
            "centralidea",
        ]
        let lines: Set<String> = ["relationship", "arrow", "relation", "relationship_arrow", "relationshiparrow"]
        let allowed = containers.union(records).union(lines)
        guard allowed.contains(root.local) else { throw MapError.unsupportedVersion }
        let old = family == .legacy
        func walk(_ node: XMLTree, parent: String?) throws {
            try Task.checkCancellation()
            let name = node.local
            func attr(_ keys: String...) -> String? {
                for key in keys {
                    if let value = node.field(key), !value.isEmpty { return value }
                    if let child = node.part(key) {
                        if let explicit = child.field("PlainText") ?? child.field("value") { return explicit }
                        let value = child.plainText()
                        if !value.isEmpty { return value }
                    }
                }
                return nil
            }
            if lines.contains(name) {
                table.arrows.append(
                    (
                        attr("relationship_arrow_source_id", "source", "from", "fromid", "start"),
                        attr("relationship_arrow_target_id", "target", "to", "toid", "end"),
                        attr("name", "title", "text") ?? ""
                    ))
                return
            }
            var current = parent
            if records.contains(name) {
                let label =
                    old
                    ? attr("name", "title")
                    : attr("txt", "title", "text", "caption", "label", "name", "description")
                var topic = OutlineTopic(label ?? "", key: attr("id", "uuid", "uid", "oid", "topicid", "branchid"))
                if let group = node.part("boundary") {
                    topic.boundary = group.field("title") ?? group.field("name") ?? group.part("title")?.text ?? ""
                } else if node.flag("hasBoundary") {
                    topic.boundary = ""
                }
                topic.note = old ? attr("text", "note") : attr("note", "notes", "annotation")
                topic.folded = ["1", "true", "yes"].contains(
                    attr("branch_is_collapsed", "collapsed", "folded")?.lowercased() ?? "")
                topic.box = ["1", "true", "box", "bubble"].contains(attr("boxbranch", "shape")?.lowercased() ?? "")
                topic.left = attr("position", "side").map { $0.lowercased() == "left" }
                if let url = attr("link", "href", "url", "hyperlink") ?? node.part("hyperlink")?.field("url") {
                    topic.links = [url]
                }
                let art = attr("imagefilename", "branch_image_filename") ?? node.part("image")?.field("src")
                topic.picture = image(art, in: archive)
                topic.family = attr("font_name", "fontname")
                topic.points = attr("font_size", "fontsize").flatMap(Double.init)
                func color(_ raw: String?) -> String? {
                    raw.flatMap { value in
                        let code = IMXStyle.color(value, or: "")
                        return code.isEmpty ? nil : code
                    }
                }
                topic.foreground = color(attr("branch_text_colour", "textcolor", "fontcolor"))
                topic.stroke = color(attr("branch_colour", "color", "linecolor"))
                topic.fill = color(attr("branch_background_colour", "fillcolor"))
                topic.task = legacyTask(
                    start: attr("task_start_date", "startdate"), end: attr("task_end_date", "duedate"),
                    progress: attr("task_percent_complete", "progress"),
                    priority: attr("task_priority", "priority"), unix: old)
                if old {
                    if let flag = attr("font_style").flatMap(Int.init), (0...3).contains(flag) {
                        topic.bold = flag & 1 != 0
                        topic.italic = flag & 2 != 0
                    }
                    if var item = topic.task {
                        if let name = attr("branch_resource_name") {
                            guard name.utf8.count <= 8192 else { throw MapError.limitExceeded }
                            item.resources = [ProjectResource(name)]
                        }
                        if let managed = attr("branch_project_managed") {
                            item.managed = !["false", "0"].contains(managed.lowercased())
                        }
                        if ["true", "1"].contains(attr("branch_milestone")?.lowercased() ?? "") {
                            try item.convert(to: .milestone)
                        }
                        topic.task = item
                    }
                }
                current = try table.append(
                    topic, parent: attr("parent_id", "parentid", "parent", "parentuid") ?? parent,
                    order: attr("branch_order", "order", "index").flatMap(Int.init))
            } else if old, let center = attr("mindmap_root_node") {
                table.declaredRoot = center
            }
            for child in node.children where allowed.contains(child.local) {
                try walk(child, parent: current)
            }
        }
        try walk(root, parent: nil)
    }
}
