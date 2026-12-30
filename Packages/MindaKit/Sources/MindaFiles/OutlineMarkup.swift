import Foundation

extension XMLTree {
    /// Adapter input can use a namespace prefix. Names in the legacy
    /// outline vocabularies are compared independent of prefix and case.
    var local: String { String(name.split(separator: ":").last ?? "").lowercased() }
    func field(_ name: String) -> String? {
        if let exact = attributes[name] { return exact }
        let key = name.lowercased()
        let found = attributes.keys.filter {
            String($0.split(separator: ":").last ?? "").lowercased() == key
        }
        guard found.count == 1, let match = found.first else { return nil }
        return attributes[match]
    }
    func part(_ names: String...) -> XMLTree? {
        var node = self
        for name in names {
            let key = name.lowercased()
            guard let child = node.children.first(where: { $0.local == key }) else { return nil }
            node = child
        }
        return node
    }
    func parts(_ named: String) -> [XMLTree] {
        let key = named.lowercased()
        return children.filter { $0.local == key }
    }
    func plainText() -> String {
        var result = ""
        func walk(_ item: XMLTree) {
            let key = item.local
            if item.name == "text:s" {
                let count = item["text:c"].flatMap(Int.init) ?? 1
                result += String(repeating: " ", count: max(1, min(count, 512)))
                return
            }
            switch key {
            case "script", "style", "object", "iframe", "head", "embed": return
            case "br", "cr", "line-break": result += "\n"; return
            case "tab": result += "\t"; return
            default: break
            }
            if item.children.isEmpty { result += item.text; return }
            let block = ["p", "li", "div", "tr", "h1", "h2", "h3"].contains(key)
            if block && !result.isEmpty && !result.hasSuffix("\n") { result += "\n" }
            result += item.initialText
            for child in item.children {
                walk(child)
                result += child.followingText
            }
            if block && !result.hasSuffix("\n") { result += "\n" }
        }
        walk(self)
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
