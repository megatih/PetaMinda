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
        let span: Int
        var color: GlyphImage?
    }
    private struct Line {
        let glyphs: [Glyph]
        let width: CGFloat
        let ascent: CGFloat
        let descent: CGFloat
    }

    private var colors = ColorGlyphs()
    private var widths: [String: DeviceAdvances?] = [:]
    private var fonts: [String: CTFont] = [:]
    private var outlines: [String: [CGGlyph: CGPath]] = [:]

    private func font(_ style: IdeaStyle) -> CTFont {
        let key = "\(style.fontFamily)/\(style.fontSize)/\(style.bold)/\(style.italic)"
        if let cached = fonts[key] { return cached }
        let family = style.fontFamily.replacingOccurrences(of: ".plain", with: "")
        let face: String
        switch family {
        case "Dialog", "SansSerif": face = "ArialMT"
        case "Arial Unicode MS": face = "ArialUnicodeMS"
        case "MS UI Gothic", "ＭＳ Ｐゴシック", "MS PGothic": face = "HiraginoSans-W4"
        case "メイリオ": face = "HiraginoSans-W3"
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

    private static let fragmentKey = NSAttributedString.Key("PetaMindaLabelFragment")

    /// Shape all styled runs as one line so the typesetter can determine the
    /// visual order of multilingual text before positioning it along a curve.
    private func shape(
        _ text: String, style base: IdeaStyle, resolution: CGFloat? = nil, fragments: [LabelRun] = []
    ) -> Line {
        let original = text as NSString
        let key = NSAttributedString.Key(kCTFontAttributeName as String)
        var attributes: [NSAttributedString.Key: Any] = [:]
        if resolution != nil { attributes[NSAttributedString.Key(kCTKernAttributeName as String)] = 0 }
        let string: NSAttributedString
        if fragments.isEmpty {
            attributes[key] = font(base)
            string = NSAttributedString(string: text, attributes: attributes)
        } else {
            let rich = NSMutableAttributedString(string: "")
            for (slot, fragment) in fragments.enumerated() {
                var style = base
                fragment.apply(to: &style)
                attributes[key] = font(style)
                attributes[Self.fragmentKey] = slot
                rich.append(NSAttributedString(string: fragment.text, attributes: attributes))
            }
            string = rich
        }
        let line = CTLineCreateWithAttributedString(string)
        let runs = CTLineGetGlyphRuns(line) as NSArray
        var result = [Glyph]()
        var widthDelta: CGFloat = 0
        var ascent: CGFloat = 0, descent: CGFloat = 0
        let width = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
        for element in runs {
            let run = element as! CTRun
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let span = fragments.isEmpty ? 0 : attributes[Self.fragmentKey] as? Int ?? 0
            var style = base
            if fragments.indices.contains(span) { fragments[span].apply(to: &style) }
            let japanese = ["MS UI Gothic", "MS PGothic", "ＭＳ Ｐゴシック"].contains(style.fontFamily)
            let fallback = attributes[kCTFontAttributeName] as! CTFont
            let family = CTFontCopyPostScriptName(fallback) as String
            let canDrawColor = CTFontGetSymbolicTraits(fallback).contains(.traitColorGlyphs)
            let cacheKey = family + "/\(CTFontGetSize(fallback))"
            var measured: DeviceAdvances?
            if let resolution {
                let pixels = Int((CTFontGetSize(fallback) * resolution).rounded())
                let id = cacheKey + "/" + String(pixels)
                if let entry = widths[id] {
                    measured = entry
                } else {
                    measured = DeviceAdvances(fallback, pixels: pixels)
                    widths.updateValue(measured, forKey: id)
                }
            }
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var origins = [CGPoint](repeating: .zero, count: count)
            var advances = [CGSize](repeating: .zero, count: count)
            let all = CFRange(location: 0, length: 0)
            CTRunGetGlyphs(run, all, &glyphs)
            CTRunGetPositions(run, all, &origins)
            CTRunGetAdvances(run, all, &advances)
            var sourceIndices = [CFIndex](repeating: 0, count: count)
            if japanese { CTRunGetStringIndices(run, all, &sourceIndices) }
            for (i, glyph) in glyphs.enumerated() {
                let path: CGPath
                if let cached = outlines[cacheKey]?[glyph] {
                    path = cached
                } else {
                    path = CTFontCreatePathForGlyph(fallback, glyph, nil) ?? CGMutablePath()
                    outlines[cacheKey, default: [:]][glyph] = path
                }
                var advance = advances[i].width
                if let resolution, advance > 0, let hinted = measured?[glyph], hinted > 0 {
                    advance = hinted / resolution
                }
                var shape = path
                if japanese, advance > 0, sourceIndices[i] >= 0, sourceIndices[i] < original.length {
                    // Preserve full-width ideographs and give spelling and
                    // punctuation proportional advances on the substitute face.
                    let code = original.character(at: sourceIndices[i])
                    var ratio: CGFloat = 1
                    var vertical: CGFloat = 1
                    var shift: CGFloat = 0
                    switch code {
                    case 0x30...0x39:
                        ratio = style.fontSize * 0.5 / advance
                        vertical = 0.9
                    case 0x20...0x7E:
                        ratio = 0.84
                        vertical = 0.92
                    case 0xff08, 0x300C, 0x300E:
                        shift = -advance / 2
                        advance /= 2
                    case 0xff09, 0x300D, 0x300F, 0x3001, 0x3002:
                        advance /= 2
                    case 0x3041...0x30FF:
                        ratio = 0.85
                    default: break
                    }
                    advance *= ratio
                    var transform = CGAffineTransform(translationX: shift, y: 0).scaledBy(x: ratio, y: vertical)
                    shape = path.copy(using: &transform) ?? path
                }
                let corrected = CGPoint(x: origins[i].x + widthDelta, y: origins[i].y)
                let color =
                    canDrawColor && path.isEmpty && advance > 0
                    ? colors.image(glyph, font: fallback, face: family) : nil
                result.append(Glyph(path: shape, origin: corrected, advance: advance, span: span, color: color))
                widthDelta += advance - advances[i].width
            }
        }
        if let resolution {
            var cursor: CGFloat = 0
            var adjusted = [Glyph]()
            for glyph in result {
                // Preserve the shaped positions of combining marks.
                let quantized = (glyph.advance * resolution).rounded() / resolution
                let x = glyph.advance == 0 ? glyph.origin.x : cursor
                adjusted.append(
                    Glyph(
                        path: glyph.path, origin: CGPoint(x: x, y: glyph.origin.y), advance: quantized,
                        span: glyph.span, color: glyph.color))
                cursor += quantized
            }
            // The preview reserves logical height separately from ink height.
            // Older Latin and proportional Japanese fonts use extra leading
            // at caption sizes. Never move outlines to compensate for a font.
            let metrics: CGFloat
            let style = base
            let px = (style.fontSize * resolution).rounded()
            let caption = px <= 12
            switch style.fontFamily {
            case "Arial", "ArialMT":
                metrics = caption ? ascent + descent + 0.5 / resolution : style.fontSize * 1.06
            case "Trebuchet MS":
                metrics = style.fontSize * 1.095
            case "Verdana":
                metrics = style.fontSize * 1.205
            case "Dialog", "Dialog.plain", "SansSerif":
                metrics = ascent + descent + 0.65 / resolution
            case "MS PGothic", "ＭＳ Ｐゴシック":
                metrics = max(1, style.fontSize + 2 - (caption ? 1 : 1.5) / resolution)
            case "MS UI Gothic":
                metrics = caption ? style.fontSize + 0.5 / resolution : style.fontSize
            case "メイリオ": metrics = style.fontSize * 1.21
            case "Arial Unicode MS": metrics = style.fontSize * 1.245
            default: metrics = ascent + descent
            }
            return Line(
                glyphs: adjusted, width: cursor, ascent: fragments.isEmpty ? metrics - descent : ascent,
                descent: descent)
        }
        return Line(glyphs: result, width: width + widthDelta, ascent: ascent, descent: descent)
    }

    /// Break text at Core Text's language-aware boundaries. An overlong Latin
    /// word stays together and scales with the block. Explicit blank lines count.
    func measured(_ title: String, style: IdeaStyle, fragments: [LabelRun] = []) -> CGSize {
        let shaped = shape(
            title.replacingOccurrences(of: "\n", with: " "), style: style,
            fragments: branchSpans(fragments, resolution: nil))
        return CGSize(width: shaped.width, height: shaped.ascent + shaped.descent)
    }

    private func wrapped(_ text: String, style: IdeaStyle, width: CGFloat) -> [Line] {
        let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
        let face = font(style)
        var rows = [Line]()
        for paragraph in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            if rows.count >= 80 { break }
            let source = String(paragraph)
            if source.isEmpty {
                rows.append(shape("", style: style))
                continue
            }
            let rich = NSAttributedString(string: source, attributes: [fontKey: face])
            let typesetter = CTTypesetterCreateWithAttributedString(rich)
            var position = 0
            while position < rich.length, rows.count < 80 {
                var end = position + CTTypesetterSuggestLineBreak(typesetter, position, max(1, width))
                if end == position {
                    end = position + (source as NSString).rangeOfComposedCharacterSequence(at: position).length
                }
                let utf16 = source as NSString
                func isLatinWord(_ at: Int) -> Bool {
                    let value = utf16.character(at: at)
                    return (48...57).contains(value) || (65...90).contains(value) || (97...122).contains(value)
                }
                if end < rich.length, isLatinWord(end - 1), isLatinWord(end) {
                    while end < rich.length, isLatinWord(end) { end += 1 }
                }
                let substring = utf16.substring(with: NSRange(location: position, length: end - position))
                rows.append(shape(substring.trimmingCharacters(in: .whitespaces), style: style))
                position = end
            }
        }
        return rows
    }

    func box(_ text: String, style: IdeaStyle, rect: CGRect, color: ((GlyphImage) -> Void)? = nil) -> CGPath {
        guard !text.isEmpty, rect.width > 0, rect.height > 0 else { return CGMutablePath() }
        let margin = min(max(3, style.spacing), min(rect.width, rect.height) / 4)
        let rows = wrapped(text, style: style, width: rect.width - 2 * margin)
        let lineHeight = style.fontSize * 1.15
        let height = CGFloat(rows.count) * lineHeight
        let width = rows.map(\.width).max() ?? 0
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
                let place = transform.translatedBy(x: glyph.origin.x, y: glyph.origin.y)
                path.addPath(glyph.path, transform: place)
                if let image = glyph.color { color?(image.placed(place)) }
            }
            if style.underline {
                path.addRect(CGRect(x: x, y: y + 2, width: line.width * scale, height: max(0.7, scale)))
            }
        }
        return path
    }

    /// Shape the whole paragraph to retain line-break opportunities across
    /// styled runs. Measure and draw the visible outline for each color.
    func styledBox(
        _ fragments: [LabelRun], style: IdeaStyle, rect: CGRect,
        resolution: CGFloat? = nil, color: ((GlyphImage) -> Void)? = nil
    ) -> [String: CGPath] {
        let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
        let text = NSMutableAttributedString(string: "")
        var spans = [(NSRange, IdeaStyle)]()
        var current = style
        for fragment in fragments {
            fragment.apply(to: &current)
            if let resolution { current.fontSize = max(1, floor(fragment.size * resolution)) / resolution }
            let content = NSAttributedString(string: fragment.text, attributes: [fontKey: font(current)])
            spans.append((NSRange(location: text.length, length: content.length), current))
            text.append(content)
        }
        guard text.length > 0, rect.width > 0, rect.height > 0 else { return [:] }
        let source = text.string as NSString
        let typesetter = CTTypesetterCreateWithAttributedString(text)
        let margin = min(max(3, style.spacing), min(rect.width, rect.height) / 4)
        let width = max(1, rect.width - 2 * margin)
        var rows = [(range: NSRange, height: CGFloat, baseline: CGFloat, width: CGFloat)]()
        var start = 0
        var height: CGFloat = 0
        var widest: CGFloat = 0
        while start < text.length, rows.count < 80 {
            var size = CTTypesetterSuggestLineBreak(typesetter, start, width)
            if size <= 0 { size = source.rangeOfComposedCharacterSequence(at: start).length }
            let line = CTTypesetterCreateLine(typesetter, CFRange(location: start, length: size))
            var asc: CGFloat = 0, desc: CGFloat = 0, gap: CGFloat = 0
            let length = max(
                0, CTLineGetTypographicBounds(line, &asc, &desc, &gap) - CTLineGetTrailingWhitespaceWidth(line))
            let advance = max(1, asc + desc + max(0, gap))
            rows.append((NSRange(location: start, length: size), advance, height + asc, length))
            height += advance
            widest = max(widest, length)
            start += size
        }
        let factor = min(1, width / max(widest, 1), max(1, rect.height - 2 * margin) / max(height, 1))
        var paint = [String: CGMutablePath]()
        for row in rows {
            let left =
                switch style.alignment {
                case "left": rect.minX + margin
                case "right": rect.maxX - margin - row.width * factor
                default: rect.midX - row.width * factor / 2
                }
            var x = left
            let y = rect.midY + (row.baseline - height / 2) * factor
            for (range, ink) in spans {
                let part = NSIntersectionRange(range, row.range)
                if part.length == 0 { continue }
                let substring = source.substring(with: part).trimmingCharacters(in: .newlines)
                let line = shape(substring, style: ink)
                let path = paint[ink.text, default: CGMutablePath()]
                let transform = CGAffineTransform(translationX: x, y: y).scaledBy(x: factor, y: -factor)
                for glyph in line.glyphs {
                    let place = transform.translatedBy(x: glyph.origin.x, y: glyph.origin.y)
                    path.addPath(glyph.path, transform: place)
                    if let image = glyph.color { color?(image.placed(place)) }
                }
                if ink.underline {
                    path.addRect(CGRect(x: x, y: y + 2, width: line.width * factor, height: max(0.6, factor)))
                }
                x += line.width * factor
                paint[ink.text] = path
            }
        }
        return paint
    }

    struct CurvedLabel {
        let path: CGPath
        let extent: CGRect
        let baseline: Curve
        var colors: [String: CGPath] = [:]
        var images: [GlyphImage] = []
    }

    private func branchSpans(_ fragments: [LabelRun], resolution: CGFloat?) -> [LabelRun] {
        var spans = [LabelRun]()
        for var fragment in fragments where !fragment.text.isEmpty {
            fragment.text = fragment.text.replacingOccurrences(of: "\n", with: " ")
            if let resolution { fragment.size = max(1, floor(fragment.size * resolution)) / resolution }
            if spans.last?.sameAttributes(as: fragment) == true {
                spans[spans.count - 1].text += fragment.text
            } else {
                spans.append(fragment)
            }
        }
        return spans
    }

    func branch(
        _ text: String, style: IdeaStyle, path: Branch, iconSpace: CGFloat,
        resolution: CGFloat? = nil, margin desired: CGFloat = 15, fragments: [LabelRun] = []
    ) -> CurvedLabel {
        let tapered = path.start != path.end
        let tip = tapered ? path.end / 2 : 0
        var baseline = path.labelCurve(clearance: 8 + tip)
        var images = [GlyphImage]()
        var paint = [String: CGMutablePath]()
        let spans = branchSpans(fragments, resolution: resolution)
        let line = shape(
            text.replacingOccurrences(of: "\n", with: " "), style: style, resolution: resolution, fragments: spans)
        let result = CGMutablePath()
        var limits = CGRect.null
        guard line.width > 0 else {
            return CurvedLabel(path: result, extent: .null, baseline: baseline)
        }
        if baseline.length <= 0.01 {
            // Preserve a title even if the endpoints coincide. Do not move the
            // authored ideas or invent a connection in the document.
            let point = path.curve.at(1).position
            let clearance = max(style.fontSize * 1.5, path.obstruction?.height ?? 0) + 8
            let length = min(960, line.width) + iconSpace + desired * 2
            baseline = Curve(
                points: [
                    CGPoint(x: point.x, y: point.y - clearance),
                    CGPoint(x: point.x + length, y: point.y - clearance),
                ], smooth: false)
        }
        let margin = min(baseline.length * 0.35, desired)
        var lead = max(path.forkInset, path.labelObstruction(on: baseline) + margin)
        if path.obstruction != nil, style.alignment == "labelSpaced" { lead += margin }
        var trail = margin + iconSpace
        let room = max(style.fontSize, baseline.length - lead - trail)
        let scale = max(0.2, min(1, room / line.width))
        let spare = max(0, room - line.width * scale)
        var spacing: CGFloat = 0
        switch style.alignment {
        case "start", "alignLabelStart": trail += spare
        case "end", "alignLabelEnd": lead += spare
        case "fit" where line.glyphs.count > 1, "labelSpaced" where line.glyphs.count > 1:
            spacing = spare / CGFloat(max(1, line.glyphs.count - 1))
        default:
            lead += spare / 2
            trail += spare / 2
        }
        let fromStart = path.reversed ? trail : lead
        let pixelAllowance: CGFloat = resolution != nil ? tip : 0
        let padding: CGFloat
        if let resolution, !tapered {
            let largeGothic =
                ["MS PGothic", "ＭＳ Ｐゴシック"].contains(style.fontFamily)
                && (style.fontSize * resolution).rounded() > 12
            padding = style.fontFamily == "Arial" || largeGothic ? 0.5 / resolution : 0
        } else {
            padding = 0
        }
        for (i, glyph) in line.glyphs.enumerated() {
            let distance = fromStart + glyph.origin.x * scale + CGFloat(i) * spacing
            let location = baseline.at(distance / baseline.length)
            let transform = CGAffineTransform(translationX: location.position.x, y: location.position.y)
                .rotated(by: location.angle)
                .scaledBy(x: scale, y: -scale)
                .translatedBy(x: 0, y: glyph.origin.y)
            result.addPath(glyph.path, transform: transform)
            if let image = glyph.color { images.append(image.placed(transform)) }
            let logical = CGRect(
                x: 0, y: -line.descent, width: glyph.advance,
                height: max(0, line.ascent + 2 * line.descent - pixelAllowance - padding))
            limits = limits.union(logical.applying(transform))
            let fragment = spans.indices.contains(glyph.span) ? spans[glyph.span] : nil
            let underline = fragment?.underline ?? style.underline
            let bar = CGRect(x: 0, y: -2, width: glyph.advance, height: 1)
            if underline { result.addRect(bar, transform: transform) }
            if let ink = fragment?.color {
                let path = paint[ink, default: CGMutablePath()]
                path.addPath(glyph.path, transform: transform)
                if underline { path.addRect(bar, transform: transform) }
                paint[ink] = path
            }
        }
        return CurvedLabel(path: result, extent: limits, baseline: baseline, colors: paint, images: images)
    }

}
