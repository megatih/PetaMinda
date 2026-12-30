import AppKit
import Foundation
import MindaCore
import MindaRender
import SwiftUI

extension NSColor {
    var mapHex: String? {
        guard let rgb = usingColorSpace(.sRGB) else { return nil }
        let bytes = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent].map {
            min(255, max(0, Int(($0 * 255).rounded())))
        }
        return String(format: "#%02X%02X%02X", bytes[0], bytes[1], bytes[2])
    }
    static func ideaColor(_ code: String) -> NSColor {
        if code.isEmpty { return .textColor }
        return NSColor(cgColor: .mapColor(code)) ?? .textColor
    }
}

enum NoteText {
    static func attributed(_ note: MapNote) -> NSAttributedString {
        let value = NSMutableAttributedString()
        let fonts = NSFontManager.shared
        for span in note.spans {
            let run = span.label
            var traits: NSFontTraitMask = []
            if run.bold { traits.insert(.boldFontMask) }
            if run.italic { traits.insert(.italicFontMask) }
            let base =
                fonts.font(withFamily: run.family, traits: traits, weight: 5, size: run.size)
                ?? NSFont(name: run.family, size: run.size) ?? .systemFont(ofSize: run.size)
            let font = fonts.convert(base, toHaveTrait: traits)
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment =
                switch span.alignment {
                case "center": .center
                case "right": .right
                case "justify": .justified
                default: .natural
                }
            var attributes: [NSAttributedString.Key: Any] = [
                .font: font, .foregroundColor: NSColor.ideaColor(run.color), .paragraphStyle: paragraph,
            ]
            if run.underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            if span.strike { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if let color = span.background { attributes[.backgroundColor] = NSColor.ideaColor(color) }
            if let link = span.link, let url = MapLink(name: link, kind: .web, address: link).externalURL {
                attributes[.link] = url
            }
            value.append(NSAttributedString(string: run.text, attributes: attributes))
        }
        return value
    }

    static func read(_ value: NSAttributedString) -> MapNote {
        var result = [NoteSpan]()
        value.enumerateAttributes(in: NSRange(location: 0, length: value.length)) { attributes, range, _ in
            let text = (value.string as NSString).substring(with: range)
            guard !text.isEmpty else { return }
            var span = NoteSpan(text)
            if let font = attributes[.font] as? NSFont {
                let traits = NSFontManager.shared.traits(of: font)
                span.label.bold = traits.contains(.boldFontMask)
                span.label.italic = traits.contains(.italicFontMask)
                span.label.size = max(1, min(512, font.pointSize))
                span.label.family = font.familyName ?? ""
            }
            if let ink = attributes[.foregroundColor] as? NSColor, ink != .textColor {
                span.label.color = ink.mapHex ?? ""
            }
            span.background = (attributes[.backgroundColor] as? NSColor)?.mapHex
            span.label.underline = (attributes[.underlineStyle] as? Int ?? 0) != 0
            span.strike = (attributes[.strikethroughStyle] as? Int ?? 0) != 0
            if let destination = (attributes[.link] as? URL)?.absoluteString ?? attributes[.link] as? String {
                span.link =
                    MapLink(name: destination, kind: .web, address: destination).externalURL?.absoluteString
            }
            switch (attributes[.paragraphStyle] as? NSParagraphStyle)?.alignment {
            case .center: span.alignment = "center"
            case .right: span.alignment = "right"
            case .justified: span.alignment = "justify"
            default: break
            }
            result.append(span)
        }
        return MapNote(result)
    }

    static func rtf(_ note: MapNote) throws -> Data {
        let value = attributed(note)
        return try value.data(
            from: NSRange(location: 0, length: value.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
    }
}
