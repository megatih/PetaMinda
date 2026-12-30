import Foundation
import MindaCore

enum Markup {
    /// Encode both kinds of quote. Use references for line breaks in
    /// attributes, which XML parsers would otherwise normalize to spaces.
    static func escape(_ value: String, attribute: Bool = false) throws -> String {
        var result = ""
        result.reserveCapacity(value.utf8.count)
        for c in value.unicodeScalars {
            switch c.value {
            case 38: result += "&amp;"
            case 60: result += "&lt;"
            case 62: result += "&gt;"
            case 34: result += "&quot;"
            case 39: result += "&apos;"
            case 9 where attribute: result += "&#9;"
            case 10 where attribute: result += "&#10;"
            case 13: result += "&#13;"
            case 9, 10, 32...0xD7FF, 0xE000...0xFFFD, 0x10000...0x10FFFF: result.unicodeScalars.append(c)
            default: throw MapError.invalidFile
            }
        }
        return result
    }
    static func name(_ value: String) throws {
        func letter(_ c: UInt8) -> Bool { (65...90).contains(c) || (97...122).contains(c) || c == 95 || c == 58 }
        guard let first = value.utf8.first, letter(first), value.utf8.count <= 256,
            value.utf8.allSatisfy({ letter($0) || (48...57).contains($0) || $0 == 45 || $0 == 46 })
        else {
            throw MapError.invalidFile
        }
    }
}

extension XMLTree {
    @discardableResult
    func add(_ name: String, _ attributes: [String: String] = [:], text: String = "") -> XMLTree {
        let node = XMLTree(name, attributes)
        node.text = text
        children.append(node)
        return node
    }
    func encoded(limit: Int = 64 * 1024 * 1024) throws -> Data {
        var result = Data()
        func put(_ text: String) throws {
            guard limit >= result.count, text.utf8.count <= limit - result.count else {
                throw MapError.limitExceeded
            }
            result.append(contentsOf: text.utf8)
        }
        var budget = 1_000_000
        func write(_ node: XMLTree, _ depth: Int) throws {
            budget -= 1
            guard budget >= 0, depth < 80, node.attributes.count < 512 else { throw MapError.limitExceeded }
            if budget.isMultiple(of: 256) { try Task.checkCancellation() }
            try Markup.name(node.name)
            try put("<" + node.name)
            for key in node.attributes.keys.sorted() {
                try Markup.name(key)
                try put(" " + key + "=\"" + Markup.escape(node[key] ?? "", attribute: true) + "\"")
            }
            if node.children.isEmpty && node.text.isEmpty { try put("/>"); return }
            try put(">")
            if !node.text.isEmpty { try put(Markup.escape(node.text)) }
            for item in node.children { try write(item, depth + 1) }
            try put("</" + node.name + ">")
        }
        try Task.checkCancellation()
        try put("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n")
        try write(self, 0)
        return result
    }
}
