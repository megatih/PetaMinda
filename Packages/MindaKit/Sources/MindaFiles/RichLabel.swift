import Foundation
import MindaCore

/// A small, bounded reader for saved title markup. Legacy writers sometimes
/// omit closing spans before the end of a paragraph. Restrict interpretation
/// to text, basic emphasis and inline CSS. No linked resources or media.
enum RichLabel {
    static func read(_ html: String, base: IdeaStyle) -> [LabelRun]? {
        guard html.utf8.count < 1_048_576, html.contains("<") else { return nil }
        var remaining = html[...]
        var paragraphs = [[LabelRun]]()
        var row = [LabelRun]()
        var stack = [(String, IdeaStyle)]()
        var style = base
        var budget = 16_384
        var count = 0
        func finish(empty: Bool = false) {
            while !row.isEmpty {
                let n = row.count - 1
                let last = row[n].text
                row[n].text = String(last.reversed().drop(while: \.isWhitespace).reversed())
                if !row[n].text.isEmpty { break }
                row.removeLast()
            }
            if empty || !row.isEmpty { paragraphs.append(row) }
            row = []
            style = base
            stack.removeAll(keepingCapacity: true)
        }
        func include(_ value: Substring) {
            var text = entities(value).filter { !$0.isNewline }
            if row.isEmpty { text = String(text.drop(while: \.isWhitespace)) }
            guard !text.isEmpty else { return }
            let fragment = LabelRun(text, style: style)
            if row.last?.sameAttributes(as: fragment) == true {
                row[row.count - 1].text += text
            } else {
                row.append(fragment)
                count += 1
            }
        }
        while !remaining.isEmpty {
            budget -= 1
            guard budget > 0, count < 4096, paragraphs.count < 256, stack.count < 64 else { return nil }
            guard remaining.first == "<" else {
                let next = remaining.firstIndex(of: "<") ?? remaining.endIndex
                include(remaining[..<next])
                remaining = remaining[next...]
                continue
            }
            guard let close = remaining.firstIndex(of: ">") else { return nil }
            let header = remaining[remaining.index(after: remaining.startIndex)..<close]
            remaining = remaining[remaining.index(after: close)...]
            let closing = header.first == "/"
            let name = header.dropFirst(closing ? 1 : 0).prefix(while: { $0.isLetter }).lowercased()
            switch name {
            case "body", "html": continue
            case "p": finish(empty: closing)
            case "br": finish(empty: true)
            case "span", "b", "strong", "i", "em", "u":
                if closing {
                    guard let at = stack.lastIndex(where: { $0.0 == name }) else { continue }
                    style = stack[at].1
                    stack.removeSubrange(at...)
                } else {
                    stack.append((name, style))
                    switch name {
                    case "b", "strong": style.bold = true
                    case "i", "em": style.italic = true
                    case "u": style.underline = true
                    default:
                        guard let css = attribute(in: header) else { continue }
                        IMXStyle.applyCSS(css, to: &style)
                    }
                }
            default: return nil
            }
        }
        finish()
        var output = [LabelRun]()
        for (index, line) in paragraphs.enumerated() {
            if index != 0, !output.isEmpty { output[output.count - 1].text += "\n" }
            output += line
        }
        return output.isEmpty ? nil : output
    }

    private static func attribute(in header: Substring) -> String? {
        guard let start = header.range(of: "style=", options: .caseInsensitive)?.upperBound,
            start < header.endIndex, header[start] == "\"" || header[start] == "'"
        else { return nil }
        let suffix = header[header.index(after: start)...]
        guard let end = suffix.firstIndex(of: header[start]) else { return nil }
        return String(suffix[..<end])
    }

    private static func entities(_ source: Substring) -> String {
        guard source.contains("&") else { return String(source) }
        let known = ["amp": "&", "lt": "<", "gt": ">", "nbsp": " ", "quot": "\"", "apos": "'"]
        var text = "", remaining = source
        while let start = remaining.firstIndex(of: "&") {
            text += remaining[..<start]
            remaining = remaining[remaining.index(after: start)...]
            guard let end = remaining.prefix(12).firstIndex(of: ";") else { text += "&"; continue }
            let name = String(remaining[..<end])
            if let replacement = known[name] {
                text += replacement
            } else if name.hasPrefix("#") {
                let hex = name.hasPrefix("#x")
                if let n = UInt32(name.dropFirst(hex ? 2 : 1), radix: hex ? 16 : 10), n > 0,
                    let scalar = UnicodeScalar(n)
                {
                    text.unicodeScalars.append(scalar)
                } else {
                    text += "&" + name + ";"
                }
            } else {
                text += "&" + name + ";"
            }
            remaining = remaining[remaining.index(after: end)...]
        }
        text += remaining
        return text
    }
}
