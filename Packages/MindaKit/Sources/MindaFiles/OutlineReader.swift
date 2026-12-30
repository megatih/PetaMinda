import Foundation
import MindaCore

public enum OutlineFormat: String, CaseIterable, Sendable {
    case opml = "OPML"
    case text = "Indented Text"
    case freeMind = "FreeMind"
    case novaMind = "NovaMind"
    case mindManager = "MindManager"
    case xmind = "XMind"
    case legacy = "iMindMap 4"
    case iThoughts = "iThoughts"
    case mindGenius = "MindGenius"
    case conceptDraw = "ConceptDraw MINDMAP"
    case iMindQ = "iMindQ"
    case mindMeister = "MindMeister"
    case word = "Microsoft Word"
    public var extensions: [String] {
        switch self {
        case .opml: ["opml", "xml"]
        case .text: ["txt"]
        case .freeMind: ["mm"]
        case .novaMind: ["nmind"]
        case .mindManager: ["mmap"]
        case .xmind: ["xmind"]
        case .legacy: ["imm"]
        case .iThoughts: ["itmz", "itm"]
        case .mindGenius: ["mgmx"]
        case .conceptDraw: ["cdmz", "cdmm"]
        case .iMindQ: ["dmmx", "dmm"]
        case .mindMeister: ["mind"]
        case .word: ["doc", "docx"]
        }
    }
    public init?(pathExtension: String) {
        let key = pathExtension.lowercased()
        guard let value = Self.allCases.first(where: { $0.extensions.contains(key) }) else { return nil }
        self = value
    }
}

public struct OutlineImport: Sendable {
    public let file: MapFile
    public let format: OutlineFormat
    public let notices: [ExchangeNotice]
}

public enum OutlineReader {
    public static func read(_ data: Data, pathExtension: String, title: String = "Imported Map") throws
        -> OutlineImport
    {
        try Task.checkCancellation()
        guard let hint = OutlineFormat(pathExtension: pathExtension) else { throw MapError.unsupportedVersion }
        guard data.count <= MapArchive.maximumSize else { throw MapError.limitExceeded }
        let builder = OutlineAssembly(title)
        switch hint {
        case .text:
            guard data.count <= 2_000_000 else { throw MapError.limitExceeded }
            guard !data.contains(0), let string = String(data: data, encoding: .utf8) else {
                throw MapError.invalidFile
            }
            let fragment = try MapFragment(
                outline: string.hasPrefix("\u{feff}") ? String(string.dropFirst()) : string)
            var parents = [IdeaID: Int]()
            for item in fragment.map.ideas {
                parents[item.id] = try builder.add(
                    OutlineTopic(item.title), under: item.parent.flatMap { parents[$0] })
            }
        case .word:
            try builder.word(data, binary: pathExtension.lowercased() == "doc")
        case .legacy, .iThoughts, .mindGenius, .conceptDraw, .iMindQ, .mindMeister:
            try builder.legacy(OutlineContainer(data), family: hint)
        case .novaMind, .mindManager, .xmind:
            let archive = try OutlineContainer(data)
            switch hint {
            case .novaMind: try builder.novaMind(archive)
            case .mindManager: try builder.mindManager(archive)
            default: try builder.xmind(archive)
            }
        case .opml, .freeMind:
            let root = try XMLTree.read(data)
            let automatic = pathExtension.lowercased() == "xml"
            if root.local == "map", hint == .freeMind || automatic {
                try builder.freeMind(root)
                return try builder.finish(.freeMind)
            }
            guard root.local == "opml", hint == .opml else { throw MapError.invalidFile }
            try builder.opml(root)
        }
        return try builder.finish(hint)
    }
}

extension OutlineAssembly {
    func opml(_ root: XMLTree) throws {
        if let heading = root.part("head", "title")?.text, !heading.isEmpty { title = heading }
        guard let body = root.part("body") else { throw MapError.invalidFile }
        func collect(_ node: XMLTree, under parent: Int?) throws {
            guard let label = node.field("text") ?? node.field("title") else { throw MapError.invalidFile }
            var topic = OutlineTopic(label)
            topic.note = node.field("note") ?? node.field("_note") ?? node.part("note")?.plainText()
            topic.box =
                ["1", "true", "yes"].contains(node.field("boxbranch")?.lowercased() ?? "")
                || node.field("type") == "boxbranch"
            topic.folded = node.field("collapsed") == "true"
            if let address = node.field("url") ?? node.field("xmlUrl") ?? node.field("htmlUrl")
                ?? node.field("link")
            {
                topic.links = [address]
            }
            if let type = node.field("type")?.lowercased(), !["link", "boxbranch"].contains(type) {
                warnings.insert(.incomplete)
            }
            let i = try add(topic, under: parent)
            for item in node.parts("outline") { try collect(item, under: i) }
        }
        for item in body.parts("outline") { try collect(item, under: nil) }
    }

    func freeMind(_ root: XMLTree) throws {
        warnings.insert(.arranged)
        let symbols = [
            "button_ok": "symbols.tick", "button_cancel": "symbols.cross", "flag": "flags.greenflag",
            "help": "symbols.question", "idea": "symbols.star", "messagebox_warning": "symbols.alert",
            "full-1": "numbers.n1", "full-2": "numbers.n2", "full-3": "numbers.n3", "full-4": "numbers.n4",
            "full-5": "numbers.n5", "stop-sign": "symbols.alert", "attach": "documents.text",
            "clock": "hardware.clock",
        ]
        func collect(_ node: XMLTree, under parent: Int?) throws {
            let rich = node.parts("richcontent")
            let label =
                node.field("TEXT") ?? rich.first { $0.field("TYPE")?.lowercased() == "node" }?.plainText() ?? ""
            var topic = OutlineTopic(label, key: node.field("ID"))
            topic.note = rich.first { $0.field("TYPE")?.lowercased() == "note" }?.plainText()
            if let address = node.field("LINK") {
                if address.hasPrefix("#") {
                    connect(topic.key, String(address.dropFirst()))
                } else {
                    topic.links = [address]
                }
            }
            topic.folded = node.field("FOLDED")?.lowercased() == "true"
            topic.box = node.field("STYLE")?.lowercased() == "bubble"
            topic.left = node.field("POSITION").map { $0.lowercased() == "left" }
            topic.foreground = node.field("COLOR")
            topic.fill = node.field("BACKGROUND_COLOR")
            topic.stroke = node.part("edge")?.field("COLOR")
            if let font = node.part("font") {
                topic.family = font.field("NAME")
                topic.points = font.field("SIZE").flatMap(Double.init)
                topic.bold = font.field("BOLD").map { $0.lowercased() == "true" }
                topic.italic = font.field("ITALIC").map { $0.lowercased() == "true" }
            }
            for icon in node.parts("icon") {
                if let name = icon.field("BUILTIN"), let key = symbols[name] {
                    topic.icons.append(key)
                } else {
                    warnings.insert(.icons)
                }
            }
            for line in node.parts("arrowlink") { connect(topic.key, line.field("DESTINATION")) }
            let index = try add(topic, under: parent)
            for child in node.parts("node") { try collect(child, under: index) }
        }
        for node in root.parts("node") { try collect(node, under: nil) }
    }
}
