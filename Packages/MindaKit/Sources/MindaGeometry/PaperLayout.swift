import CoreGraphics
import Foundation

public enum PaperError: LocalizedError, Equatable, Sendable {
    case page, pages, margins, dimensions, printer
    public var errorDescription: String? {
        switch self {
        case .page: "Enter page numbers within the preview, for example 1, 3-5."
        case .pages: "The layout needs too many pages. Use Fit to Page or a smaller poster grid."
        case .margins: "Reduce the margins or increase the paper size to leave room for the drawing."
        case .dimensions: "Check the drawing, font and page dimensions."
        case .printer: "The Mac couldn’t prepare this print job. You can save the preview as a PDF."
        }
    }
}

public struct PageMargins: Sendable, Equatable, Codable {
    public var top: CGFloat
    public var bottom: CGFloat
    public var leading: CGFloat
    public var trailing: CGFloat
    public init(_ all: CGFloat = 32) { top = all; bottom = all; leading = all; trailing = all }
}

public struct PaperSettings: Sendable, Equatable, Codable {
    public enum Format: String, CaseIterable, Sendable, Codable {
        case a4 = "A4", a3 = "A3", a5 = "A5", letter = "US Letter", legal = "US Legal", tabloid = "Tabloid",
            custom = "Custom"
    }
    public enum Direction: String, CaseIterable, Sendable, Codable {
        case automatic = "Automatic", portrait = "Portrait", landscape = "Landscape"
    }
    public enum Scale: String, CaseIterable, Sendable, Codable {
        case fit = "Fit to Page", actual = "Actual Size", half = "Half Size", grid = "Poster Grid"
    }
    public var margins = PageMargins()
    public var format = Format.a4
    public var custom = CGSize(width: 600, height: 900)
    public var direction = Direction.automatic
    public var scale = Scale.fit
    public var columns = 2
    public var rows = 2
    public var header = ""
    public var footer = ""
    public var numbered = true
    public var font = "Helvetica Neue"
    public var fontSize: CGFloat = 11
    public var color = "#21364B"
    public init() {}

    public var portraitSize: CGSize {
        switch format {
        case .a3: CGSize(width: 842, height: 1191)
        case .a4: CGSize(width: 595, height: 842)
        case .a5: CGSize(width: 420, height: 595)
        case .letter: CGSize(width: 612, height: 792)
        case .legal: CGSize(width: 612, height: 1008)
        case .tabloid: CGSize(width: 792, height: 1224)
        case .custom: CGSize(width: min(custom.width, custom.height), height: max(custom.width, custom.height))
        }
    }
}

/// A poster is one drawing centered on a surface composed of exactly
/// adjacent printable rectangles. The page clip and margin are applied
/// after selecting the camera. Edges retain fractional point coordinates.
public struct PaperLayout: Equatable, Sendable {
    public static let maximum = 512
    public let size: CGSize
    public let content: CGRect
    public let columns: Int
    public let rows: Int
    public let scale: CGFloat
    public let settings: PaperSettings
    public let area: CGRect
    public var count: Int { columns * rows }

    public init(_ drawing: CGRect, settings s: PaperSettings) throws {
        guard drawing.origin.isMapPoint, (0.001...210_000_000).contains(drawing.size.width),
            (0.001...210_000_000).contains(drawing.size.height),
            (6...48).contains(s.fontSize), !s.font.isEmpty, s.font.utf8.count <= 256,
            s.header.utf8.count <= 8192, s.footer.utf8.count <= 8192
        else { throw PaperError.dimensions }
        if s.format == .custom, (!s.custom.width.isFinite || !s.custom.height.isFinite) {
            throw PaperError.dimensions
        }
        let a = s.portraitSize
        guard (144...4320).contains(a.width), (144...4320).contains(a.height) else { throw PaperError.dimensions }
        let b = CGSize(width: a.height, height: a.width)
        let m = s.margins
        guard [m.top, m.bottom, m.leading, m.trailing].allSatisfy({ (0...4320).contains($0) }) else {
            throw PaperError.margins
        }
        let x = s.scale == .grid ? s.columns : 1
        let y = s.scale == .grid ? s.rows : 1
        guard (1...16).contains(x), (1...16).contains(y) else { throw PaperError.pages }
        let top = m.top + (s.header.isEmpty ? 0 : s.fontSize * 1.7 + 8)
        let bottom = m.bottom + (s.footer.isEmpty && !s.numbered ? 0 : s.fontSize * 1.7 + 8)
        func space(_ sheet: CGSize) -> CGRect {
            CGRect(
                x: m.leading, y: top, width: sheet.width - m.leading - m.trailing,
                height: sheet.height - top - bottom)
        }
        let preferred: CGFloat? = s.scale == .half ? 0.5 : s.scale == .actual ? 1 : nil
        func score(_ sheet: CGSize) -> CGFloat {
            let frame = space(sheet)
            guard frame.size.width >= 48, frame.size.height >= 48 else { return -.infinity }
            if let preferred {
                return -ceil(drawing.width * preferred / frame.width)
                    * ceil(drawing.height * preferred / frame.height)
            }
            return min(CGFloat(x) * frame.width / drawing.width, CGFloat(y) * frame.height / drawing.height)
        }
        let sheet: CGSize
        switch s.direction {
        case .portrait: sheet = a
        case .landscape: sheet = b
        case .automatic: sheet = score(a) >= score(b) ? a : b
        }
        let frame = space(sheet)
        guard frame.size.width >= 48, frame.size.height >= 48 else { throw PaperError.margins }
        size = sheet; content = frame; settings = s; area = drawing
        if let preferred {
            columns = max(1, Int(ceil(drawing.width * preferred / frame.width)))
            rows = max(1, Int(ceil(drawing.height * preferred / frame.height)))
            scale = preferred
        } else {
            columns = x; rows = y
            scale = score(sheet)
        }
        guard columns * rows <= Self.maximum else { throw PaperError.pages }
    }

    public func camera(_ page: Int) throws -> Camera {
        guard (0..<count).contains(page) else { throw PaperError.page }
        let column = CGFloat(page % columns)
        let row = CGFloat(page / columns)
        let x = (CGFloat(columns) / 2 - column) * content.width - area.midX * scale
        let y = (CGFloat(rows) / 2 - row) * content.height - area.midY * scale
        return Camera(scale: scale, offset: CGPoint(x: x, y: y))
    }
}

public enum PrintPages {
    public static func select(_ expression: String, total: Int) throws -> IndexSet {
        guard (1...PaperLayout.maximum).contains(total) else { throw PaperError.pages }
        let text = expression.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return IndexSet(integersIn: 0..<total) }
        guard text.utf8.count <= 4096 else { throw PaperError.page }
        var result = IndexSet()
        for part in text.replacingOccurrences(of: "–", with: "-").split(
            separator: ",", omittingEmptySubsequences: false)
        {
            let pair = part.split(separator: "-", omittingEmptySubsequences: false)
            func number(_ field: Substring) throws -> Int {
                let value = field.trimmingCharacters(in: .whitespaces)
                guard value.utf8.allSatisfy({ (48...57).contains($0) }),
                    let n = Int(value), (1...total).contains(n)
                else { throw PaperError.page }
                return n - 1
            }
            guard let first = pair.first, let last = pair.last, pair.count <= 2 else { throw PaperError.page }
            let a = try number(first), b = try number(last)
            guard b >= a else { throw PaperError.page }
            result.insert(integersIn: a...b)
        }
        return result
    }
}
