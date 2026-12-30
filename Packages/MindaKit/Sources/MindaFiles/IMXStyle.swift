import CoreGraphics
import Foundation
import MindaCore

struct IMXStyle {
    var values: [String: String] = [:]

    init(_ raw: String?) {
        for pair in (raw ?? "").split(separator: ";") {
            guard let equals = pair.firstIndex(of: "=") else { continue }
            values[String(pair[..<equals])] = String(pair[pair.index(after: equals)...])
        }
    }

    subscript(_ key: String) -> String? { values[key] }

    func number(_ key: String) -> CGFloat? {
        guard let raw = self[key], let n = Double(raw), n.isFinite else { return nil }
        return n
    }

    static func color(_ raw: String?, or fallback: String) -> String {
        guard let raw else { return fallback }
        if raw.first == "#", raw.count == 7, UInt32(raw.dropFirst(), radix: 16) != nil { return raw }
        if raw.count == 8, raw.lowercased().hasPrefix("ff"), UInt32(raw, radix: 16) != nil {
            return "#" + raw.suffix(6)
        }
        if let code = Int64(raw) { return String(format: "#%06X", UInt32(truncatingIfNeeded: code) & 0xffffff) }
        return ["white": "#FFFFFF", "black": "#000000", "none": "none"][raw.lowercased()] ?? fallback
    }

    static func applyRichLabel(_ html: String, to idea: inout Idea) {
        guard let formatted = RichLabel.read(html, base: idea.style), let first = formatted.first else { return }
        let plain = formatted.map(\.text).joined()
        if !idea.title.isEmpty, plain.filter({ !$0.isWhitespace }) != idea.title.filter({ !$0.isWhitespace }) {
            return
        }
        idea.title = plain
        if formatted.allSatisfy({ $0.sameAttributes(as: first) }) {
            first.apply(to: &idea.style)
        } else {
            idea.labelRuns = formatted
        }
    }

    static func applyCSS(_ css: String, to style: inout IdeaStyle) {
        for property in css.split(separator: ";") {
            let pair = property.split(separator: ":", maxSplits: 1)
            guard pair.count == 2 else { continue }
            let value = pair[1].trimmingCharacters(in: .whitespaces)
            switch pair[0].trimmingCharacters(in: .whitespaces).lowercased() {
            case "font-size":
                let plain = value.hasSuffix("pt") ? String(value.dropLast(2)) : value
                if let size = Double(plain), (1...1024).contains(size) { style.fontSize = size }
            case "font-family":
                if !value.isEmpty && value.utf8.count < 256 { style.fontFamily = value }
            case "color": style.text = color(value, or: style.text)
            case "font-weight": style.bold = value == "bold" || (Int(value) ?? 0) >= 600
            case "font-style": style.italic = value == "italic"
            case "text-decoration": style.underline = value.contains("underline")
            default: break
            }
        }
    }

    func apply(to style: inout IdeaStyle) {
        style.ink = Self.color(self["strokeColor"], or: style.ink)
        style.text = Self.color(self["fontColor"], or: style.text)
        style.fill = Self.color(self["fillColor"], or: style.fill)
        if let percent = number("fillOpacity"), (0...100).contains(percent) {
            style.fillOpacity = percent / 100
        }
        style.fontFamily = self["fontFamily"] ?? style.fontFamily
        style.fontSize = number("fontSize") ?? style.fontSize
        let traits = Int(self["fontStyle"] ?? "0") ?? 0
        style.bold = traits & 1 == 1
        style.italic = traits & 2 == 2
        style.underline = traits & 4 == 4
        style.variant = self["fontVariant"] ?? style.variant
        style.alignment = self["branchLabelAlign"] ?? self["align"] ?? style.alignment
        style.shape = self["shape"] ?? style.shape
        style.rounded = self["rounded"] == "true"
        style.startWidth = number("startWidth")
        style.endWidth = number("endWidth")
        style.spacing = number("spacing") ?? 0
        style.strokeWidth = number("strokeWidth") ?? style.strokeWidth
        style.layer = self["zIndex"].flatMap(Int.init) ?? style.layer
    }
}

extension MapTheme {
    static func read(_ meta: XMLTree) -> MapTheme {
        var theme = MapTheme()
        theme.paper = IMXStyle.color(meta["Background"] ?? meta.child("Background")?["value"], or: "#FFFFFF")
        theme.showIcons = meta["iconsVisible"] != "false"
        let graphics = meta.child("GraphicsOption")
        theme.shadows = graphics?["shadows"] == "true"
        let widths = graphics?["branch_thickness"]?.split(separator: ",").compactMap { Double($0) }
        theme.widths = widths?.count == 3 ? widths!.map { CGFloat($0) } : [35, 5, 1]
        theme.organic = Int(meta.child("LayoutOption")?["organicness"] ?? "0") ?? 0
        if let colors = meta.child("ColorOption") {
            let palette = colors.children.compactMap { $0["code"] }.map { IMXStyle.color($0, or: "#222222") }
            if !palette.isEmpty { theme.palette = palette }
        }
        theme.name = "Imported"
        return theme
    }
}
