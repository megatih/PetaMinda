import CoreGraphics
import CoreText
import Foundation
import MindaCore
import MindaGeometry

/// A PDF's page indices, including handouts, stay stable when the user
/// chooses a subset. Captions use the page numbers in the full document.
public struct PaperBook {
    public let layout: PaperLayout
    public let count: Int
    private enum Content {
        case drawing(Artwork)
        case handout(SlideScene, Int, Int)
    }
    private let content: Content

    public init(_ art: Artwork, settings: PaperSettings) throws {
        layout = try PaperLayout(art.area, settings: settings)
        count = layout.count
        content = .drawing(art)
    }

    public init(file: MapFile, deck: SlideDeck, perPage: Int, settings: PaperSettings) throws {
        guard [1, 2, 4, 6].contains(perPage), !deck.slides.isEmpty,
            deck.slides.count <= perPage * PaperLayout.maximum
        else { throw PaperError.pages }
        try Task.checkCancellation()
        try file.validate()
        count = (deck.slides.count + perPage - 1) / perPage
        let columns = perPage >= 4 ? 2 : 1
        let rows = perPage / columns
        let size = CGSize(width: 960 * columns, height: 540 * rows)
        var fit = settings
        fit.scale = .fit
        layout = try PaperLayout(CGRect(origin: .zero, size: size), settings: fit)
        content = .handout(try SlideScene(file, deck: deck), columns, rows)
    }

    public func pdf(pages: IndexSet? = nil) throws -> Data {
        let selected = pages ?? IndexSet(integersIn: 0..<count)
        guard let first = selected.first, first >= 0, let last = selected.last, last < count else {
            throw PaperError.page
        }
        try Task.checkCancellation()
        var sheet = CGRect(origin: .zero, size: layout.size)
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data),
            let cg = CGContext(consumer: consumer, mediaBox: &sheet, nil)
        else { throw MapError.invalidFile }
        let limit = 256 * 1024 * 1024
        do {
            defer { cg.closePDF() }
            for page in selected {
                try Task.checkCancellation()
                try autoreleasepool {
                    cg.beginPDFPage(nil)
                    defer { cg.endPDFPage() }
                    cg.translateBy(x: 0, y: sheet.height)
                    cg.scaleBy(x: 1, y: -1)
                    try draw(cg, page: page)
                }
                guard data.length <= limit else { throw MapError.limitExceeded }
            }
        }
        guard data.length <= limit else { throw MapError.limitExceeded }
        return data as Data
    }

    private func draw(_ cg: CGContext, page: Int) throws {
        let rect = layout.content
        captions(cg, page: page)
        cg.clip(to: rect)
        cg.translateBy(x: rect.minX, y: rect.minY)
        switch content {
        case .drawing(let art):
            try art.draw(in: cg, camera: layout.camera(page), size: rect.size)
        case .handout(let scene, let columns, let rows):
            let width = rect.width / CGFloat(columns), height = rect.height / CGFloat(rows)
            let gap: CGFloat = columns * rows > 1 ? min(12, min(width, height) * 0.15) : 0
            let w = min(width - gap, (height - gap) * 16 / 9)
            let size = CGSize(width: w, height: w * 9 / 16)
            for slot in 0..<(columns * rows) {
                let index = page * columns * rows + slot
                guard scene.deck.slides.indices.contains(index) else { break }
                try Task.checkCancellation()
                cg.saveGState()
                defer { cg.restoreGState() }
                cg.translateBy(
                    x: width * CGFloat(slot % columns) + (width - size.width) / 2,
                    y: height * CGFloat(slot / columns) + (height - size.height) / 2)
                cg.clip(to: CGRect(origin: .zero, size: size))
                try scene.draw(PresentationFrame(index: index), in: cg, size: size)
            }
        }
    }

    private func captions(_ cg: CGContext, page: Int) {
        let s = layout.settings
        let font = CTFontCreateWithName(s.font as CFString, s.fontSize, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor.mapColor(s.color),
        ]
        func make(_ text: String) -> CTLine {
            let source = text.split(whereSeparator: \.isNewline).joined(separator: " ")
            return CTLineCreateWithAttributedString(NSAttributedString(string: source, attributes: attrs))
        }
        let area = layout.content, height = s.fontSize * 1.7
        func line(_ title: String, in frame: CGRect, right: Bool = false) {
            guard !title.isEmpty, frame.size.width > 0 else { return }
            let full = make(title)
            let width = CTLineGetTypographicBounds(full, nil, nil, nil)
            let fit = width <= frame.width ? full : CTLineCreateTruncatedLine(full, frame.width, .end, make("…"))
            guard let fit else { return }
            cg.saveGState()
            let previous = cg.textMatrix
            cg.clip(to: frame)
            cg.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
            cg.textPosition = CGPoint(
                x: frame.minX + CTLineGetPenOffsetForFlush(fit, right ? 1 : 0, frame.width),
                y: frame.midY + (CTFontGetAscent(font) - CTFontGetDescent(font)) * 0.5)
            CTLineDraw(fit, cg)
            cg.textMatrix = previous
            cg.restoreGState()
        }
        line(s.header, in: CGRect(x: area.minX, y: s.margins.top, width: area.width, height: height))
        var footer = CGRect(x: area.minX, y: area.maxY + 8, width: area.width, height: height)
        if s.numbered {
            let numbers = "\(page+1) / \(count)"
            let w = min(ceil(CTLineGetTypographicBounds(make(numbers), nil, nil, nil)) + 2, area.width)
            line(numbers, in: CGRect(x: area.maxX - w, y: footer.minY, width: w, height: height), right: true)
            footer.size.width -= w + 10
        }
        line(s.footer, in: footer)
    }
}
