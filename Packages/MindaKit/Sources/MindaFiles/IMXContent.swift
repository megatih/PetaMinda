import Foundation
import MindaCore

/// Decode only known, typed properties. File paths and unsupported addresses
/// from other systems are kept for display and manual reconnection.
struct IMXContent {
    let keys: Set<String>
    private var tags: [String: MapTag] = [:]
    private var names: [[String]: MapTag] = [:]
    private(set) var library: [MapTag] = []

    init(keys: Set<String>, cells: [XMLTree]) throws {
        self.keys = keys
        let labels = cells.flatMap { node in
            node.child("properties")?.children.filter { $0["key"] == "com.thinkbuzan.gaia.cell.tags" }
                .flatMap { Self.items($0, "tag") } ?? []
        }
        var labelNames = [String: String]()
        for value in labels {
            if let id = value["id"] { labelNames[id] = value["name"] }
        }
        for value in labels {
            guard let id = value["id"], tags[id] == nil, let title = value["name"],
                !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { continue }
            let group = value["parentid"].flatMap { labelNames[$0] } ?? ""
            let key = [group.lowercased(), title.lowercased()]
            if let known = names[key] { tags[id] = known; continue }
            guard library.count < 4096 else { throw MapError.limitExceeded }
            let tag = MapTag(name: title, group: group, color: IMXStyle.color(value["colour"], or: "#177D83"))
            names[key] = tag
            tags[id] = tag
            library.append(tag)
        }
    }

    static func items(_ field: XMLTree, _ type: String) -> [XMLTree] {
        field.children.compactMap { $0.name == type ? $0 : $0.child(type) }
    }

    func read(_ fields: [XMLTree]) -> IdeaContent {
        var result = IdeaContent()
        for field in fields {
            switch field["key"] {
            case "com.thinkbuzan.gaia.cell.notes":
                let text = field.child("Notes")?.text ?? field.text
                if !text.isEmpty { result.note = Self.note(text) }
            case "com.thinkbuzan.gaia.entities.Comment":
                for comment in Self.items(field, "Comment") where !comment.text.isEmpty {
                    let ticks = comment["time"].flatMap(Int64.init) ?? 0
                    let date = Date(timeIntervalSince1970: Double(ticks) / 1000)
                    result.comments.append(MapComment(comment.text, author: comment["author"] ?? "", date: date))
                }
            case "com.thinkbuzan.gaia.cell.hyperlinks":
                result.links += Self.items(field, "hyperlink").compactMap(Self.link)
            case "com.thinkbuzan.gaia.cell.audionotes2", "com.thinkbuzan.gaia.entities.AudioNote":
                for clip in Self.items(field, "AudioNotes") {
                    guard let id = clip.child("id")?.text else { continue }
                    let key = "data/" + id + ".wav"
                    let name = (clip.child("description")?.text ?? id) + ".wav"
                    let seconds = clip.child("duration").flatMap { Double($0.text) }.flatMap {
                        (0...604800).contains($0) ? $0 : nil
                    }
                    let available = keys.contains(key) && ResourceName.valid(key)
                    result.links.append(
                        MapLink(
                            name: MapLink.safe(name) ? name : "Audio.wav",
                            kind: available ? .audio : .unresolved, address: available ? "" : key,
                            resourceKey: available ? key : nil, seconds: seconds))
                }
            case "com.thinkbuzan.gaia.cell.tags":
                for value in Self.items(field, "tag") {
                    if let id = value["id"].flatMap({ tags[$0]?.id }), !result.tagIDs.contains(id) {
                        result.tagIDs.append(id)
                    }
                }
            default: continue
            }
        }
        return result
    }

    static func note(_ text: String) -> MapNote {
        var base = IdeaStyle()
        base.fontSize = 15
        base.text = ""
        guard let lines = RichLabel.read(text, base: base) else { return MapNote(text) }
        return MapNote(
            lines.map { run in
                var span = NoteSpan(run.text)
                span.label = run
                span.label.size = min(512, max(1, run.size))
                return span
            })
    }

    static func link(_ node: XMLTree) -> MapLink? {
        guard var raw = node.child("link")?.text, !raw.isEmpty else { return nil }
        let type = node.child("linkType")?.text.uppercased()
        let kind: MapLink.Kind = type == "WEB" ? .web : type == "EMAIL" ? .email : .unresolved
        if kind == .email, raw.lowercased().hasPrefix("mailto:") { raw.removeFirst(7) }
        guard !raw.isEmpty else { return nil }
        var link = MapLink(name: node["pmName"] ?? raw, kind: kind, address: raw)
        if link.externalURL == nil { link.kind = .unresolved }
        link.fullScreen = node["fullscreen"].flatMap(Bool.init)
        link.preview = node["preview"].flatMap(Bool.init)
        link.autoplay = node["autoplay"].flatMap(Bool.init)
        return link
    }
}
