import Foundation
import MindaCore

public enum OutlineWriter {
    public static func opml(_ file: MapFile, includeNotes: Bool = true) throws -> ExchangeFile {
        let graph = try file.map.index()
        let root = XMLTree("opml", ["version": "2.0"])
        root.add("head").add("title", text: file.map.title)
        let body = root.add("body")
        var nodes = [IdeaID: XMLTree]()
        for id in graph.traversal {
            try Task.checkCancellation()
            guard let i = graph.positions[id], (graph.depth[id] ?? 0) <= 76 else { throw MapError.limitExceeded }
            let idea = file.map.ideas[i]
            let parent = idea.parent.flatMap { nodes[$0] } ?? body
            var attributes = ["text": idea.title]
            if idea.kind == .box { attributes["boxbranch"] = "true" }
            if idea.collapsed { attributes["collapsed"] = "true" }
            if includeNotes, let text = idea.content.note?.text { attributes["note"] = text }
            if let link = idea.content.links.lazy.compactMap(\.externalURL).first {
                attributes["type"] = "link"
                attributes["url"] = link.absoluteString
            }
            nodes[id] = parent.add("outline", attributes)
        }
        return ExchangeFile(data: try root.encoded(), notices: notes(file, plain: false))
    }

    public static func text(_ file: MapFile) throws -> ExchangeFile {
        let graph = try file.map.index()
        var output = Data()
        for id in graph.traversal {
            try Task.checkCancellation()
            guard let i = graph.positions[id], let depth = graph.depth[id],
                depth <= 10_000, output.count + depth <= 2_000_000
            else { throw MapError.limitExceeded }
            let line = file.map.ideas[i].title.components(separatedBy: .newlines).joined(separator: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            output.append(Data(repeating: 9, count: depth))
            output.append(contentsOf: (line.isEmpty ? "Untitled" : line).utf8)
            output.append(10)
            guard output.count <= 2_000_000 else { throw MapError.limitExceeded }
        }
        guard graph.traversal.count <= MapFragment.itemLimit else { throw MapError.limitExceeded }
        return ExchangeFile(data: output, notices: notes(file, plain: true))
    }

    private static func notes(_ file: MapFile, plain: Bool) -> Set<ExchangeNotice> {
        var messages: Set<ExchangeNotice> = [.outline]
        if !file.map.pictures.isEmpty
            || file.map.ideas.contains(where: {
                $0.imageKey != nil || $0.content.links.contains { $0.resourceKey != nil }
            })
        {
            messages.insert(.attachments)
        }
        if file.map.ideas.contains(where: { $0.isHidden || $0.collapsed }) { messages.insert(.hidden) }
        if plain { messages.insert(.textOnly) }
        return messages
    }
}
