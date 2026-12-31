import CoreGraphics
import Foundation
import MindaCore

public struct TemplateEntry: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let category: String
    public let subcategory: String
    public let summary: String
    public let data: Data
}

public enum IMXReader {
    public static func collection(_ data: Data) throws -> [TemplateEntry] {
        let entries = try MapArchive.unpack(data)
        var categories = [String: String]()
        var groups = [String: String]()
        var templates = [String: XMLTree]()
        if let manifest = entries["templates.xml"], let root = try? XMLTree.read(manifest),
            root.name == "Templates"
        {
            for category in root.child("Categories")?.children ?? [] {
                if let id = category["id"] { categories[id] = category["name"] }
                for group in category.children where group.name == "SubCategory" {
                    if let id = group["id"] { groups[id] = group["name"] }
                }
            }
            for file in root.child("TemplateFiles")?.children ?? [] where file.name == "TemplateFile" {
                guard let path = file["filename"], entries[path] != nil, templates[path] == nil else { continue }
                templates[path] = file
            }
        }
        let items = entries.keys.sorted().compactMap { path -> TemplateEntry? in
            guard path.lowercased().hasSuffix(".imx"), let data = entries[path] else { return nil }
            let name = path as NSString
            let file = templates[path]
            let title =
                file?["name"].flatMap { $0.isEmpty ? nil : $0 }
                ?? (name.lastPathComponent as NSString).deletingPathExtension
            let category =
                categories[file?["category"] ?? ""]
                ?? (name.deletingLastPathComponent as NSString).lastPathComponent
            return TemplateEntry(
                id: path, title: title, category: category,
                subcategory: groups[file?["subcategory"] ?? ""] ?? "", summary: file?["description"] ?? "",
                data: data)
        }
        guard !items.isEmpty else { throw MapError.invalidFile }
        return items
    }

    public static func read(_ data: Data) throws -> MapFile {
        try read(members: MapArchive.unpack(data))
    }

    static func read(members: [String: Data]) throws -> MapFile {
        var entries = members
        guard entries[".protected"] == nil else { throw MapError.unsupportedVersion }
        guard let graph = entries["data.xml"], let metadata = entries["mapmeta.xml"] else {
            throw MapError.invalidFile
        }
        entries.removeValue(forKey: "thumbnail.png")
        let root = try XMLTree.read(graph)
        let meta = try XMLTree.read(metadata)
        guard root.name == "mmGraphModel", let cells = root.child("root")?.children, meta.name == "MapMeta" else {
            throw MapError.invalidFile
        }
        let contents = try Assembly(cells, keys: Set(entries.keys))
        var map = try contents.makeMap(metadata: meta)
        if let raw = entries["mapappmeta.xml"], let app = try? XMLTree.read(raw),
            app.name == "MapApplicationMeta", let state = app.child("presentation_state")
        {
            var preferences = DeckSettings()
            let speed = state.child("speed")?.text.lowercased() ?? ""
            preferences.speed = SlideSpeed(rawValue: speed) ?? .medium
            if state.child("animation_type")?.text == "BY_BRANCH" { preferences.order = .branches }
            if state.child("view_mode")?.text == "THREE_D" { preferences.mode = .spatial }
            // An imported preference may surface a link cue, never launch it.
            preferences.showLinks = state.child("auto_links")?.text == "true"
            map.presentationDefaults = preferences
        }
        var file = MapFile(map: map, resources: entries)
        try IMXEdits.restore(in: &file)
        try file.validate()
        return file
    }

    /// The siblings in data.xml are not guaranteed to be in dependency order.
    private struct Assembly {
        let cells: [XMLTree]
        var byID: [String: XMLTree] = [:]
        var incoming: [String: XMLTree] = [:]

        let content: IMXContent
        init(_ cells: [XMLTree], keys: Set<String>) throws {
            content = try IMXContent(keys: keys, cells: cells)
            self.cells = cells
            for cell in cells {
                let id = try cell.required("id")
                guard byID.updateValue(cell, forKey: id) == nil else { throw MapError.invalidGraph }
                if cell.name == "branch" {
                    let target = try cell.required("target")
                    guard incoming.updateValue(cell, forKey: target) == nil else { throw MapError.invalidGraph }
                }
            }
            for id in incoming.keys {
                guard let kind = byID[id]?.name, kind == "branchNode" || kind == "branchBox" else {
                    throw MapError.invalidGraph
                }
            }
        }

        func makeMap(metadata: XMLTree) throws -> MindMap {
            var map = MindMap()
            map.ideas.removeAll()
            map.theme = .read(metadata)
            map.tags = content.library
            map.hiddenDetails = Set(DetailKind.allCases.filter { metadata[$0.rawValue + "Visible"] == "false" })
            map.metadata["model"] =
                metadata["MindMapModelVersion"] ?? metadata.child("MindMapModelVersion")?["value"]
            map.metadata["title"] = metadata.child("Title")?["value"]
            for cell in cells {
                let id = try cell.required("id")
                switch cell.name {
                case "mxCell": map.containerIDs.append(id)
                case "floatingIdea", "branchNode", "branchBox":
                    map.ideas.append(try idea(cell, id: id))
                case "branch": continue
                case "image", "appcell":
                    map.pictures.append(try picture(cell, id: id))
                case "arrow":
                    map.connections.append(try connection(cell, id: id))
                default: throw MapError.unsupportedVersion
                }
            }
            IMXPlan.resolve(in: &map, metadata)
            return map
        }

        func idea(_ node: XMLTree, id: String) throws -> Idea {
            let edge = incoming[id]
            let central = node.name == "floatingIdea"
            guard central || edge != nil else { throw MapError.invalidGraph }
            let kind: IdeaKind = central ? .central : (node.name == "branchBox" ? .box : .branch)
            let owner = kind == .branch ? edge ?? node : node
            let values = Properties(owner)
            let raw = values.text("com.thinkbuzan.gaia.cell.text") ?? ""
            let title = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let geometry = node.child("mxGeometry") else { throw MapError.invalidGraph }
            let frame = try geometry.rect()
            let center = CGPoint(x: frame.midX, y: frame.midY)
            var result = Idea(
                id: id, parent: try edge?.required("source"), kind: kind,
                title: title, position: kind == .branch ? frame.origin : center)
            result.size = frame.size
            result.content = content.read(values.fields)
            result.task = try IMXPlan.read(values.fields)
            if result.task == nil, kind == .box, let edge {
                result.task = try IMXPlan.read(Properties(edge).fields)
            }
            result.incomingID = edge?["id"]
            result.richTitle = values.fields.compactMap { $0.child("HTMLLabel")?.text }.first
            result.order = values.text("com.thinkbuzan.gaia.cell.order").flatMap(Int.init) ?? 0
            result.icons =
                values.fields.first { $0["key"] == "com.thinkbuzan.gaia.cell.icons" }?.children.map(\.text) ?? []
            let style = IMXStyle(owner["style"])
            style.apply(to: &result.style)
            result.attributes = style.values
            result.collapsed = node["collapsed"] == "1" || node["collapsed"] == "true"
            result.isHidden = node["visible"] == "0" || edge?["visible"] == "0"
            if kind == .branch, !title.isEmpty {
                // A rich editor paragraph can contribute a final advance. Keep
                // it outside the editable title, including for spaced text.
                let suffix = raw.reversed().prefix(while: { $0 == " " }).prefix(64)
                if !suffix.isEmpty { result.attributes["labelSuffix"] = String(suffix) }
            }
            if let html = result.richTitle { IMXStyle.applyRichLabel(html, to: &result) }
            if kind == .branch && style["branchLabelAlign"] == nil {
                result.style.alignment = "end"
            }
            if let key = style["image"] { result.imageKey = "data/" + key }
            if let edge {
                let branch = IMXStyle(edge["style"])
                if kind == .box {
                    result.attributes["boxBorder"] = result.style.ink
                    result.attributes["branchArt"] = branch["branchArt"]
                    for key in ["manualStroke", "organic"] {
                        if let value = branch[key] { result.attributes[key] = value }
                    }
                    result.style.ink = IMXStyle.color(branch["strokeColor"], or: result.style.ink)
                    result.style.startWidth = branch.number("startWidth")
                    result.style.endWidth = branch.number("endWidth")
                }
                if let path = edge.child("mxGeometry") {
                    result.guides = try path.controlPoints()
                    if !result.guides.isEmpty { result.attributes["relativeControls"] = "true" }
                    result.sourcePoint = try path.children.first { $0["as"] == "sourcePoint" }?.point()
                    result.targetPoint = try path.children.first { $0["as"] == "targetPoint" }?.point()
                }
            }
            return result
        }

        func picture(_ node: XMLTree, id: String) throws -> Picture {
            let style = IMXStyle(node["style"])
            guard let key = style["image"], let geometry = node.child("mxGeometry"),
                let parent = byID[try node.required("parent")]
            else { throw MapError.invalidGraph }
            let owner = parent.name == "branch" ? parent["target"] : (parent.name == "mxCell" ? nil : parent["id"])
            var picture = Picture(id: id, owner: owner, key: "data/" + key, frame: try geometry.rect())
            picture.relative = geometry["relative"] == "1"
            picture.offset = try geometry.child("mxPoint")?.point() ?? .zero
            picture.rotation = style.number("rotation") ?? 0
            picture.strokeWidth = style.number("strokeWidth")
            picture.layer = style["zIndex"].flatMap(Int.init) ?? 0
            let values = Properties(node)
            picture.editor = node.name == "appcell" ? values.text("editor") : nil
            picture.workbook = values.text("com.thinkbuzan.spreadsheet").map { "data/" + $0 }
            return picture
        }

        func connection(_ node: XMLTree, id: String) throws -> Connection {
            var arrow = try Connection(id: id, from: node.required("source"), to: node.required("target"))
            let style = IMXStyle(node["style"])
            arrow.ink = IMXStyle.color(style["strokeColor"], or: arrow.ink)
            arrow.width = style.number("strokeWidth") ?? 2
            arrow.dashed = style["arrowStyle"] == "dashed"
            arrow.arrowhead = style["endArrow"] ?? "classic"
            arrow.layer = style["zIndex"].flatMap(Int.init) ?? 0
            arrow.title = Properties(node).text("com.thinkbuzan.gaia.cell.text") ?? ""
            let geometry = node.child("mxGeometry")
            arrow.points = try geometry?.controlPoints() ?? []
            // The arrow style always encodes handles along and normal to its
            // chord. In older files the geometry flag only describes the label.
            arrow.relative = style["edgeStyle"] == "arrowEdgeStyle" || geometry?["relative"] == "1"
            return arrow
        }
    }

    private struct Properties {
        let fields: [XMLTree]
        init(_ cell: XMLTree) { fields = cell.child("properties")?.children ?? [] }
        func text(_ key: String) -> String? { fields.first { $0["key"] == key }?.text }
    }
}
