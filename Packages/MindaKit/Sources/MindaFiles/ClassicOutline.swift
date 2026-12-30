import Foundation
import MindaCore

extension OutlineAssembly {
    func mindManager(_ archive: OutlineContainer) throws {
        let root = try XMLTree.read(archive.document("Document.xml"))
        guard root.local == "map" else { throw MapError.invalidFile }
        warnings.insert(.arranged)
        func visit(_ node: XMLTree, parent: Int?) throws {
            let label = node.part("Text")
            var item = OutlineTopic(label?.field("PlainText") ?? label?.plainText() ?? "", key: node.field("OId"))
            let details = node.part("NotesGroup", "NotesXhtmlData")
            item.note =
                details?.field("PreviewPlainText") ?? details?.plainText()
                ?? node.part("NotesGroup", "NotesData")?.plainText()
            if let address = node.part("Hyperlink")?.field("Url") { item.links = [address] }
            let view = node.part("TopicViewGroup")
            item.folded = ["true", "1"].contains(view?.field("Collapsed")?.lowercased() ?? "")
            if let font = label?.part("Font") {
                item.foreground = font.field("Color")
                item.family = font.field("Family") ?? font.field("Name")
                item.points = font.field("Size").flatMap(Double.init)
                item.bold = font.field("Bold").map { ["true", "1"].contains($0.lowercased()) }
                item.italic = font.field("Italic").map { ["true", "1"].contains($0.lowercased()) }
            }
            if let tint = node.part("Color")?.field("FillColor") { item.fill = tint }
            if let border = node.part("OneBoundary", "Boundary") {
                item.boundary = border.part("Text")?.field("PlainText") ?? border.field("Title") ?? ""
            }
            for part in node.part("AttachmentGroup")?.parts("AttachmentData") ?? [] {
                guard let title = part.field("FileName"), MapLink.safe(title),
                    let address = part.part("Uri")?.text.removingPercentEncoding,
                    let prefix = ["mmarch://", "mmarch:"].first(where: address.hasPrefix)
                else { warnings.insert(.incomplete); continue }
                let path = String(address.dropFirst(prefix.count))
                guard ArchivePath.valid(path), let bytes = archive.files[path] else {
                    warnings.insert(.incomplete); continue
                }
                guard item.documents.count < 1024 else { throw MapError.limitExceeded }
                item.documents.append(try embed(path: path, data: bytes, name: title))
            }
            if let art = node.part("OneImage", "Image", "ImageData") {
                if let base = art.part("Base64")?.text,
                    let bytes = Data(base64Encoded: base.filter { !$0.isWhitespace })
                {
                    item.picture = OutlineImage(bytes)
                } else {
                    item.picture = image(art.part("Uri")?.text, in: archive)
                }
                if item.picture == nil { warnings.insert(.incomplete) }
            }
            if let fields = node.part("Task") { item.task = plan(fields) }
            let index = try add(item, under: parent)
            for group in node.children where ["subtopics", "floatingtopics"].contains(group.local) {
                for part in group.parts("Topic") { try visit(part, parent: index) }
            }
        }
        for top in root.parts("OneTopic") {
            guard let topic = top.part("Topic") else { throw MapError.invalidFile }
            try visit(topic, parent: nil)
        }
        if let list = root.part("Relationships") {
            for line in list.parts("Relationship") {
                let ends = line.parts("ConnectionGroup").compactMap {
                    $0.part("Connection", "ObjectReference")?.field("OIdRef")
                }
                if ends.count == 2 { connect(ends[0], ends[1]) } else { warnings.insert(.incomplete) }
            }
        }
    }

    private func plan(_ node: XMLTree) -> PlanItem? {
        func date(_ field: String) -> ScheduleTime? {
            guard let stamp = node.field(field) else { return nil }
            return ScheduleTime(stamp: String(stamp.prefix(19)).replacingOccurrences(of: "T", with: " "))
        }
        guard let start = date("StartDate"), let end = date("DeadlineDate"), start <= end else {
            warnings.insert(.task)
            return nil
        }
        var item = PlanItem(start: start, finish: end)
        if let priority = node.field("TaskPriority").flatMap(Int.init), (0...10).contains(priority) {
            item.priority = priority
        }
        if let progress = node.field("TaskPercentage").flatMap(Double.init), (0...100).contains(progress) {
            item.progress = progress
            if progress == 100 { item.status = .complete }
        }
        return item
    }

    func novaMind(_ archive: OutlineContainer) throws {
        let root = try XMLTree.read(archive.document("Contents.xml"))
        let maps =
            root.local == "nmmap"
            ? [root] : (root.part("maps") ?? root).parts("map").compactMap { $0.part("NMMap") }
        warnings.insert(.arranged)
        func visit(_ node: XMLTree, parent: Int?, prefix: String) throws {
            let graphic = node.part("enclosedTextArea", "NMGraphic")
            let label = graphic?.part("text", "NSAttributedString", "string")?.text ?? ""
            let key = node.part("mainGraphic", "NMGraphic", "graphicNumber")?.text
            var item = OutlineTopic(label, key: key.map { prefix + $0 })
            if node.part("hasBoundary")?.text.uppercased() == "YES" { item.boundary = "" }
            if let style = graphic?.part("text", "NSAttributedString", "formatting") {
                if let font = style.part("NMWinFontAttributeName", "NMWinFont") {
                    item.family = font.part("name")?.text
                    item.points = font.part("size").flatMap { Double($0.text) }
                    item.bold = font.part("bold").map { ["yes", "true", "1"].contains($0.text.lowercased()) }
                    item.italic = font.part("italic").map { ["yes", "true", "1"].contains($0.text.lowercased()) }
                }
                if let color = style.part("NSForegroundColorAttributeName", "NSColor") {
                    let rgb = ["redComponent", "greenComponent", "blueComponent"].compactMap { key in
                        color.part(key).flatMap { Double($0.text) }
                    }
                    if rgb.count == 3, rgb.allSatisfy({ (0...1).contains($0) }) {
                        item.foreground =
                            "#" + rgb.map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
                    }
                }
            }
            if node.part("enclosedImage") != nil { warnings.insert(.incomplete) }
            let parts = node.part("attachedTextArray")?.parts("item") ?? []
            item.note = parts.compactMap {
                $0.part("NMAttachedText", "text", "NSAttributedString", "string")?.text
            }.joined(separator: "\n")
            let links = node.part("hyperlinks")?.parts("hyperlink") ?? []
            item.links = links.compactMap { $0.part("NMHyperlink", "linkURL")?.text }
            let index = try add(item, under: parent)
            for child in node.part("children")?.parts("NMMapBranch") ?? [] {
                try visit(child, parent: index, prefix: prefix)
            }
        }
        for (i, map) in maps.enumerated() {
            let prefix = "\(i)/"
            guard let item = map.part("root", "NMMapBranch") else { throw MapError.invalidFile }
            try visit(item, parent: nil, prefix: prefix)
            for line in map.part("linkLines")?.parts("linkLine") ?? [] {
                connect(
                    line.part("startGraphicNumber").map { prefix + $0.text },
                    line.part("endGraphicNumber").map { prefix + $0.text })
            }
        }
    }
}
