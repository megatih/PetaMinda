import Foundation
import MindaCore

public struct CatalogCopy: Sendable {
    public let title: String
    public let category: String
    public let subcategory: String
    public let summary: String
    public let map: ExchangeFile
    public init(
        title: String, category: String = "My Maps", subcategory: String = "General", summary: String = "",
        map: ExchangeFile
    ) {
        self.title = title
        self.category = category
        self.subcategory = subcategory
        self.summary = summary
        self.map = map
    }
}

extension IMXWriter {
    public static func collection(_ maps: [CatalogCopy]) throws -> ExchangeFile {
        guard !maps.isEmpty else { throw MapError.invalidFile }
        guard maps.count <= 4096 else { throw MapError.limitExceeded }
        let root = XMLTree("Templates")
        let groups = root.add("Categories")
        let catalog = root.add("TemplateFiles")
        var categories = [String: XMLTree]()
        var children = [[String]: String]()
        var entries = [String: Data]()
        var notices = Set<ExchangeNotice>()
        var names = Set<String>()
        var suffixes = [String: Int]()
        var available = MapArchive.maximumSize
        func valid(_ title: String) -> Bool {
            MapLink.safe(title) && title.utf8.count <= 210 && !title.hasSuffix(".")
                && title == title.trimmingCharacters(in: .whitespacesAndNewlines)
                && !title.contains(where: { "?*<>\"|".contains($0) })
        }
        for item in maps {
            try Task.checkCancellation()
            guard valid(item.title), valid(item.category), valid(item.subcategory) else {
                throw MapError.invalidFile
            }
            available -= item.map.data.count
            guard available >= 0 else { throw MapError.limitExceeded }
            _ = try IMXReader.read(item.map.data)
            let key = item.category.lowercased()
            let category =
                categories[key]
                ?? groups.add(
                    "Category",
                    ["id": UUID().uuidString, "user": "true", "name": item.category])
            categories[key] = category
            let pair = [key, item.subcategory.lowercased()]
            let sub = children[pair] ?? UUID().uuidString
            if children[pair] == nil {
                category.add("SubCategory", ["id": sub, "user": "true", "name": item.subcategory])
                children[pair] = sub
            }
            let basename = try category.required("name") + "/" + item.title
            let stem = basename.lowercased()
            var suffix = suffixes[stem] ?? 0
            var path: String
            repeat {
                suffix += 1
                path = basename + (suffix > 1 ? " \(suffix)" : "") + ".imx"
            } while !names.insert(path.lowercased()).inserted
            suffixes[stem] = suffix
            entries[path] = item.map.data
            notices.formUnion(item.map.notices)
            catalog.add(
                "TemplateFile",
                [
                    "id": UUID().uuidString, "name": item.title, "category": try category.required("id"),
                    "subcategory": sub, "user": "true", "description": item.summary, "filename": path,
                    "version": "6", "author": "",
                ])
        }
        entries["templates.xml"] = try root.encoded()
        return ExchangeFile(data: try MapArchive.pack(entries), notices: notices)
    }
}
