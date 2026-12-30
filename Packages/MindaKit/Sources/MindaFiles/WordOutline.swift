import AppKit
import MindaCore

private struct WordParagraph {
    var text = ""
    var level: Int?
    var list: Int?
    var links = [String]()
    var images = [OutlineImage]()
}

extension OutlineAssembly {
    func word(_ data: Data, binary: Bool) throws {
        let paragraphs = try binary ? legacyWord(data) : wordPackage(data)
        var stack = [(depth: Int, index: Int)]()
        var rows = [(topic: OutlineTopic, parent: Int?)]()
        var heading = 0
        var remaining = 64 * 1024 * 1024
        for paragraph in paragraphs {
            try Task.checkCancellation()
            let text = paragraph.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty || !paragraph.images.isEmpty || !paragraph.links.isEmpty else { continue }
            remaining -= text.utf8.count
            for image in paragraph.images { remaining -= image.data.count }
            guard remaining >= 0, rows.count < 200_000 else { throw MapError.limitExceeded }
            var level = paragraph.level
            if let level {
                heading = level
            } else if let list = paragraph.list {
                level = heading + 1 + list
            } else if rows.isEmpty {
                level = 0
            }
            if let level {
                while let last = stack.last, last.depth >= level { stack.removeLast() }
                let parent = stack.last?.index
                stack.append((level, rows.count))
                rows.append((OutlineTopic(text), parent))
            } else if !text.isEmpty, let slot = rows.indices.last {
                if rows[slot].topic.note == nil {
                    rows[slot].topic.note = text
                } else {
                    rows[slot].topic.note?.append("\n" + text)
                }
            }
            guard let slot = rows.indices.last else { continue }
            rows[slot].topic.links.append(contentsOf: paragraph.links)
            rows[slot].topic.additionalPictures.append(contentsOf: paragraph.images)
        }
        for row in rows { try add(row.topic, under: row.parent) }
        warnings.insert(.arranged)
    }

    private func legacyWord(_ data: Data) throws -> [WordParagraph] {
        guard data.count <= 32 * 1024 * 1024 else { throw MapError.limitExceeded }
        let container = try CompoundFile(data)
        _ = try container.read(["WordDocument"])
        let attributed = try NSAttributedString(
            data: data, options: [.documentType: NSAttributedString.DocumentType.docFormat],
            documentAttributes: nil)
        guard attributed.length <= 8_000_000 else { throw MapError.limitExceeded }
        warnings.insert(.labels)
        let text = attributed.string as NSString
        var result = [WordParagraph]()
        var start = 0
        while start < text.length {
            try Task.checkCancellation()
            let span = text.paragraphRange(for: NSRange(location: start, length: 0))
            let part = text.substring(with: span).replacingOccurrences(of: "\u{fffc}", with: "")
            let style = attributed.attribute(.paragraphStyle, at: start, effectiveRange: nil) as? NSParagraphStyle
            var level: Int?
            if let value = style?.headerLevel, (1...9).contains(value) { level = value }
            if let font = attributed.attribute(.font, at: start, effectiveRange: nil) as? NSFont,
                level == nil, font.fontDescriptor.symbolicTraits.contains(.bold), font.pointSize >= 14
            {
                level = font.pointSize >= 24 ? 0 : (font.pointSize >= 19 ? 1 : (font.pointSize >= 16 ? 2 : 3))
            }
            result.append(WordParagraph(text: part, level: level))
            guard result.count <= 200_000, NSMaxRange(span) > start else { throw MapError.limitExceeded }
            start = NSMaxRange(span)
        }
        return result
    }

    private func wordPackage(_ data: Data) throws -> [WordParagraph] {
        let archive = try OutlineContainer(data)
        guard archive.plain == nil, let content = archive["word/document.xml"],
            !archive.files.keys.contains(where: { $0.lowercased().hasSuffix("vbaproject.bin") })
        else {
            throw MapError.unsupportedVersion
        }
        let root = try XMLTree.read(content)
        guard root.local == "document", let body = root.part("body") else { throw MapError.invalidFile }
        let styles = try WordStyles(archive["word/styles.xml"])
        var links = [String: (target: String, external: Bool)]()
        if let raw = archive["word/_rels/document.xml.rels"] {
            for link in try XMLTree.read(raw).parts("Relationship") {
                if let key = link.field("Id"), let path = link.field("Target") {
                    guard links[key] == nil else { throw MapError.invalidFile }
                    links[key] = (path, link.field("TargetMode")?.lowercased() == "external")
                }
            }
        }

        func paragraph(_ node: XMLTree) throws -> WordParagraph? {
            var output = WordParagraph()
            let options = node.part("pPr")
            let style = options?.part("pStyle")?.field("val") ?? ""
            if style.lowercased().hasPrefix("toc") { return nil }
            output.level = WordStyles.outline(options) ?? styles.level(style)
            if output.level == nil, let value = options?.part("numPr", "ilvl")?.field("val").flatMap(Int.init),
                (0...8).contains(value)
            {
                output.list = value
            }

            func run(_ item: XMLTree) {
                switch item.local {
                case "del", "movefrom", "instrtext", "deltext", "ppr", "rpr", "object", "altchunk", "fallback":
                    return
                case "r":
                    if let vanishing = item.part("rPr", "vanish"),
                        !["false", "0", "off"].contains(vanishing.field("val") ?? "")
                    {
                        return
                    }
                case "t": output.text += item.text; return
                case "tab": output.text += "\t"; return
                case "br", "cr": output.text += "\n"; return
                case "hyperlink":
                    if let id = item.field("id"), let link = links[id], link.external {
                        output.links.append(link.target)
                    }
                case "drawing":
                    let name = item.part("inline", "docPr")?.field("name")
                    if name == "Map overview" || name == "Map center" { return }
                case "blip":
                    guard let key = item.field("embed"), let relation = links[key], !relation.external else {
                        warnings.insert(.unsafeLink); return
                    }
                    if let art = image("word/" + relation.target, in: archive) { output.images.append(art) }
                    return
                default: break
                }
                for child in item.children { run(child) }
            }
            run(node)
            return output
        }

        var paragraphs = [WordParagraph]()
        func collect(_ parent: XMLTree) throws {
            for node in parent.children {
                try Task.checkCancellation()
                switch node.local {
                case "p":
                    if let value = try paragraph(node) { paragraphs.append(value) }
                case "tbl":
                    for row in node.parts("tr") {
                        let cells = try row.parts("tc").map { cell in
                            try cell.parts("p").compactMap { try paragraph($0)?.text }.joined(separator: " ")
                        }
                        paragraphs.append(WordParagraph(text: cells.joined(separator: "\t")))
                    }
                case "sdt", "sdtcontent", "ins": try collect(node)
                default: continue
                }
                guard paragraphs.count <= 200_000 else { throw MapError.limitExceeded }
            }
        }
        try collect(body)
        return paragraphs
    }
}

private struct WordStyles {
    private var styles = [String: XMLTree]()
    init(_ data: Data?) throws {
        if let data {
            for item in try XMLTree.read(data).parts("style") {
                if let id = item.field("styleId") { styles[id] = item }
            }
        }
    }
    static func outline(_ options: XMLTree?) -> Int? {
        guard let value = options?.part("outlineLvl")?.field("val").flatMap(Int.init), (0...8).contains(value)
        else { return nil }
        return value + 1
    }
    func level(_ name: String) -> Int? {
        var key = name
        var visited = Set<String>()
        while !key.isEmpty, visited.count < 64, visited.insert(key).inserted {
            let style = styles[key]
            for candidate in [key, style?.part("name")?.field("val") ?? ""] {
                let normalized = candidate.lowercased().replacingOccurrences(of: " ", with: "")
                if normalized == "title" { return 0 }
                if normalized.hasPrefix("heading"), let level = Int(normalized.dropFirst(7)),
                    (1...9).contains(level)
                {
                    return level
                }
            }
            if let rank = Self.outline(style?.part("pPr")) { return rank }
            key = style?.part("basedOn")?.field("val") ?? ""
        }
        return nil
    }
}
