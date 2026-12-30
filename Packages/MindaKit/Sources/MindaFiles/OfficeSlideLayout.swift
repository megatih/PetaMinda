import CoreGraphics
import CoreText
import Foundation
import MindaCore

struct SlideBox {
    struct Text {
        let value: String
        let size: Int
        let color: String
        let family: String
        let bold: Bool
        let title: Bool
    }
    enum Content { case color(String), paragraph(Text), image(OfficeImage) }
    var frame: CGRect
    var content: Content
}

extension OfficeSlides {
    /// Editable slide formats use points on a 16:9 page.
    func layout(_ index: Int) throws -> [SlideBox] {
        let page = pages[index]
        let theme = options.theme
        let canvas = CGRect(x: 0, y: 0, width: 960, height: 540)
        if page.fullFrame, let art = page.image { return [SlideBox(frame: canvas, content: .image(art))] }
        var boxes = [SlideBox]()
        func paint(_ frame: CGRect, _ color: String) {
            boxes.append(SlideBox(frame: frame, content: .color(color)))
        }
        func label(
            _ value: String, _ frame: CGRect, _ size: Int, _ color: String, bold: Bool = false, title: Bool = false
        ) throws {
            let family = bold ? options.headingFont : options.bodyFont
            let string = value.components(separatedBy: .newlines).joined(separator: " ")
            guard string.utf8.count < 32_768 else { throw MapError.limitExceeded }
            let font = CTFontCreateWithName(family as CFString, CGFloat(size), nil)
            let face =
                bold ? CTFontCreateCopyWithSymbolicTraits(font, 0, nil, .boldTrait, .boldTrait) ?? font : font
            let run = NSAttributedString(
                string: string, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): face])
            let length = CTLineGetTypographicBounds(CTLineCreateWithAttributedString(run), nil, nil, nil)
            let actual = min(size, Int(CGFloat(size) * (frame.width - 6) / max(length, 1)))
            guard actual >= 9 else { throw MapError.limitExceeded }
            let style = SlideBox.Text(
                value: string, size: actual, color: color, family: family, bold: bold, title: title)
            boxes.append(SlideBox(frame: frame, content: .paragraph(style)))
        }
        func picture(_ image: OfficeImage, in area: CGRect) {
            let size = image.fit(width: area.width, height: area.height)
            let frame = CGRect(
                x: area.midX - size.width / 2, y: area.midY - size.height / 2, width: size.width,
                height: size.height)
            boxes.append(SlideBox(frame: frame, content: .image(image)))
        }
        let id = String(format: "%02d / %02d", index + 1, pages.count)
        if page.cover {
            paint(canvas, theme.ink)
            let lines = Self.lines(page.title, limit: page.image == nil ? 29 : 16)
            let region: CGFloat = page.image == nil ? 840 : 384
            let count = min(lines.count, 6)
            let top = 248 - CGFloat(count) * 28
            paint(CGRect(x: 55, y: top - 25, width: 74, height: 6), theme.tint)
            for (n, text) in lines.prefix(count).enumerated() {
                let value = n == count - 1 ? lines.dropFirst(n).joined(separator: " ") : text
                try label(
                    value, CGRect(x: 54, y: top + CGFloat(n) * 56, width: region, height: 65), 47, "FFFFFF",
                    bold: true, title: true)
            }
            if let art = page.image {
                let panel = CGRect(x: 460, y: 58, width: 500, height: 424)
                paint(panel, "FFFFFF")
                picture(art, in: panel.insetBy(dx: 22, dy: 22))
            }
            try label(id, CGRect(x: 55, y: 474, width: 124, height: 28), 15, theme.tint, bold: true)
        } else {
            paint(canvas, "FFFFFF")
            paint(CGRect(x: 54, y: 47, width: 62, height: 5), theme.accent)
            try label(id, CGRect(x: 832, y: 36, width: 100, height: 26), 15, theme.accent, bold: true)
            try label(
                page.title, CGRect(x: 52, y: 68, width: 855, height: 62), 40, theme.ink, bold: true, title: true)
            let width: CGFloat = page.image == nil ? 855 : 490
            for (n, line) in page.points.enumerated() {
                let y = CGFloat(n) * 47 + 158
                let x = CGFloat(line.indent) * 22
                if line.marker { paint(CGRect(x: x + 56, y: y + 13, width: 8, height: 8), theme.accent) }
                try label(
                    line.text, CGRect(x: 81 + x, y: y, width: width - x - 30, height: 39),
                    line.indent == 0 ? 23 : 20, "26384E")
            }
            if let image = page.image {
                let box =
                    page.points.isEmpty
                    ? CGRect(x: 55, y: 143, width: 850, height: 350)
                    : CGRect(x: 561, y: 153, width: 342, height: 318)
                picture(image, in: box)
            }
        }
        return boxes
    }
}
