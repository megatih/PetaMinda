import CoreGraphics
import CoreText
import Foundation
import MindaCore
import MindaGeometry

/// Shape complete strings first. Positioning individual Unicode scalars breaks ligatures,
/// combining accents, font fallback and bidirectional text.
final class TypeLayout {
    private struct Glyph {
        let path: CGPath
        let origin: CGPoint
        let advance: CGFloat
    }
    private struct Line {
        let glyphs: [Glyph]
        let width: CGFloat
        let ascent: CGFloat
        let descent: CGFloat
    }

    private var fonts: [String: CTFont] = [:]
    private var outlines: [String: [CGGlyph: CGPath]] = [:]

    private func font(_ style: IdeaStyle) -> CTFont {
        let key = "\(style.fontFamily)/\(style.fontSize)/\(style.bold)/\(style.italic)"
        if let cached = fonts[key] { return cached }
        let family = style.fontFamily.replacingOccurrences(of: ".plain", with: "")
        let face: String
        switch family {
        case "Dialog", "SansSerif", "Arial Unicode MS": face = "ArialMT"
        case "MS UI Gothic", "ＭＳ Ｐゴシック", "メイリオ", "MS PGothic": face = "HiraginoSans-W3"
        case "Segoe Print": face = "ChalkboardSE-Regular"
        case "Century Gothic": face = "Avenir-Book"
        case "Calibri": face = "Helvetica"
        case "Aharoni": face = "Arial-BoldMT"
        default: face = family
        }
        let plain =
            face.isEmpty
            ? CTFontCreateUIFontForLanguage(.system, style.fontSize, nil)
                ?? CTFontCreateWithName("Helvetica" as CFString, style.fontSize, nil)
            : CTFontCreateWithName(face as CFString, style.fontSize, nil)
        var traits: CTFontSymbolicTraits = []
        if style.bold { traits.insert(.boldTrait) }
        if style.italic { traits.insert(.italicTrait) }
        let result =
            traits.isEmpty ? plain : CTFontCreateCopyWithSymbolicTraits(plain, 0, nil, traits, traits) ?? plain
        fonts[key] = result
        return result
    }

    private func shape(_ text: String, style: IdeaStyle) -> Line {
        let face = font(style)
        let key = NSAttributedString.Key(kCTFontAttributeName as String)
        let string = NSAttributedString(string: text, attributes: [key: face])
        let line = CTLineCreateWithAttributedString(string)
        let runs = CTLineGetGlyphRuns(line) as NSArray
        var result = [Glyph]()
        var ascent: CGFloat = 0, descent: CGFloat = 0
        let width = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
        for element in runs {
            let run = element as! CTRun
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let fallback = attributes[kCTFontAttributeName] as! CTFont
            let cacheKey = (CTFontCopyPostScriptName(fallback) as String) + "/\(CTFontGetSize(fallback))"
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var origins = [CGPoint](repeating: .zero, count: count)
            var advances = [CGSize](repeating: .zero, count: count)
            let all = CFRange(location: 0, length: 0)
            CTRunGetGlyphs(run, all, &glyphs)
            CTRunGetPositions(run, all, &origins)
            CTRunGetAdvances(run, all, &advances)
            for (i, glyph) in glyphs.enumerated() {
                let path: CGPath
                if let cached = outlines[cacheKey]?[glyph] {
                    path = cached
                } else {
                    path = CTFontCreatePathForGlyph(fallback, glyph, nil) ?? CGMutablePath()
                    outlines[cacheKey, default: [:]][glyph] = path
                }
                result.append(Glyph(path: path, origin: origins[i], advance: advances[i].width))
            }
        }
        return Line(glyphs: result, width: width, ascent: ascent, descent: descent)
    }

    func box(_ text: String, style: IdeaStyle, rect: CGRect) -> CGPath {
        let rows = text.components(separatedBy: .newlines).prefix(80).map { shape($0, style: style) }
        let lineHeight = style.fontSize * 1.15
        let height = CGFloat(rows.count) * lineHeight
        let width = rows.map(\.width).max() ?? 0
        let margin = max(3, style.spacing)
        let scale = max(
            0.01, min(1, (rect.width - margin * 2) / max(1, width), (rect.height - margin * 2) / max(height, 1)))
        let path = CGMutablePath()
        for (index, line) in rows.enumerated() {
            let y =
                rect.midY + scale
                * ((CGFloat(index) + 0.5) * lineHeight - height / 2 + (line.ascent - line.descent) / 2)
            let x: CGFloat
            switch style.alignment {
            case "left": x = rect.minX + margin
            case "right": x = rect.maxX - margin - line.width * scale
            default: x = rect.midX - line.width * scale / 2
            }
            let transform = CGAffineTransform(translationX: x, y: y).scaledBy(x: scale, y: -scale)
            for glyph in line.glyphs {
                path.addPath(glyph.path, transform: transform.translatedBy(x: glyph.origin.x, y: glyph.origin.y))
            }
            if style.underline {
                path.addRect(CGRect(x: x, y: y + 2, width: line.width * scale, height: max(0.7, scale)))
            }
        }
        return path
    }

    func branch(_ text: String, style: IdeaStyle, path: Branch, iconSpace: CGFloat) -> CGPath {
        let line = shape(text.replacingOccurrences(of: "\n", with: " "), style: style)
        let result = CGMutablePath()
        guard line.width > 0, path.curve.length > 0.01 else { return result }
        let margin = min(path.curve.length * 0.12, 15 + path.end / 2)
        let lead = path.curve.length * path.visibleStart + margin
        let trail = margin + iconSpace
        let room = max(style.fontSize, path.curve.length - lead - trail)
        let scale = max(0.2, min(1, room / line.width))
        let spare = max(0, room - line.width * scale)
        var fromStart = lead
        var spacing: CGFloat = 0
        switch style.alignment {
        case "start", "alignLabelStart": break
        case "end", "alignLabelEnd": fromStart += spare
        case "fit", "labelSpaced":
            if line.glyphs.count > 1 { spacing = spare / CGFloat(line.glyphs.count - 1) }
        default: fromStart += spare / 2
        }
        let reverse = path.reversed
        let sign: CGFloat = reverse ? -1 : 1
        let length = line.width * scale + spacing * CGFloat(max(0, line.glyphs.count - 1))
        for (i, glyph) in line.glyphs.enumerated() {
            let midpoint = (glyph.origin.x + glyph.advance / 2) * scale + CGFloat(i) * spacing
            let along = fromStart + (reverse ? length - midpoint : midpoint)
            let fraction = along / path.curve.length
            let location = path.curve.at(fraction)
            let baseline = location.offset(sign * (path.width(at: fraction) * 0.5 + 3.5 + line.descent * 0.58))
            let transform = CGAffineTransform(translationX: baseline.x, y: baseline.y)
                .rotated(by: location.angle + (reverse ? .pi : 0))
                .scaledBy(x: scale, y: -scale)
                .translatedBy(x: -glyph.advance / 2, y: glyph.origin.y)
            result.addPath(glyph.path, transform: transform)
            if style.underline {
                result.addRect(CGRect(x: 0, y: -2, width: glyph.advance, height: 1), transform: transform)
            }
        }
        return result
    }
}
