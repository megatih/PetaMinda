import CoreGraphics
import Foundation
import MindaCore
import MindaRender

public enum OfficeTransition: String, Equatable, Sendable, CaseIterable {
    case none, fade, wipe, push, cover, uncover
}
public enum OfficeTheme: String, Equatable, Sendable, CaseIterable {
    case coast, orchard, twilight
    var ink: String {
        switch self {
        case .coast: "123F4A";
        case .orchard: "30482F";
        case .twilight: "24234C"
        }
    }
    var accent: String {
        switch self {
        case .coast: "058779";
        case .orchard: "97712B";
        case .twilight: "6149AE"
        }
    }
    var tint: String {
        switch self {
        case .coast: "91E6D3";
        case .orchard: "FFE0A1";
        case .twilight: "C8BFFB"
        }
    }
}

struct OfficePage {
    struct Line {
        var text: String
        var indent: Int
        var marker: Bool
    }
    var title: String
    var notes = ""
    var points = [Line]()
    var image: OfficeImage?
    var fullFrame = false
    var cover = false
}

struct OfficeSlides {
    let options: OfficeOptions
    var pages = [OfficePage]()
    var notices = Set<ExchangeNotice>()
    private var budget = 192 * 1024 * 1024

    init(_ file: MapFile, options: OfficeOptions, deck: SlideDeck? = nil, selection: IndexSet? = nil) throws {
        self.options = options
        try Task.checkCancellation()
        if let supplied = deck ?? options.deck.flatMap({ file.map.deck($0) }) {
            try frames(file, deck: supplied, selection: selection)
        } else if options.deck != nil {
            throw PresentationError.unknownDeck
        } else {
            try outline(file)
        }
        guard !pages.isEmpty else { throw PresentationError.invalidSelection }
    }

    private mutating func append(_ page: OfficePage) throws {
        try Task.checkCancellation()
        budget -= page.title.utf8.count + page.notes.utf8.count + (page.image?.data.count ?? 0)
        guard pages.count < 2500, budget >= 0 else { throw MapError.limitExceeded }
        pages.append(page)
    }

    private mutating func frames(_ file: MapFile, deck: SlideDeck, selection: IndexSet?) throws {
        let slots = selection ?? IndexSet(integersIn: deck.slides.indices)
        guard let a = slots.first, let b = slots.last, a >= 0, b < deck.slides.count else {
            throw PresentationError.invalidSelection
        }
        notices.insert(.media)
        let stage = try SlideScene(file, deck: deck)
        for index in slots {
            let title = deck.slides[index].title(in: file.map, tree: stage.drawing.layout.index)
            let image = try autoreleasepool {
                let picture = try stage.image(
                    frame: PresentationFrame(index: index), size: CGSize(width: 1600, height: 900))
                return try OfficeImage(picture, description: title)
            }
            try append(
                OfficePage(
                    title: title, notes: options.includeNotes ? stage.notes(at: index) : "", image: image,
                    fullFrame: true))
        }
    }

    private mutating func outline(_ file: MapFile) throws {
        let report = try OfficeReport(file, options: options, includePictures: true)
        notices.formUnion(report.notices)
        var current = 0
        while current < report.topics.count {
            let topic = report.topics[current]
            if topic.level == 0 {
                if options.cover || report.topics.count == 1 {
                    try append(
                        OfficePage(
                            title: topic.label, notes: topic.notes, image: topic.pictures.first, cover: true))
                    for art in topic.pictures.dropFirst() {
                        try append(OfficePage(title: topic.label, image: art))
                    }
                }
                current += 1
                continue
            }
            var end = current + 1
            while end < report.topics.count && report.topics[end].level > topic.level { end += 1 }
            let group = report.topics[current..<end]
            let details = group.map(\.notes).filter { !$0.isEmpty }.joined(separator: "\n\n")
            let art = group.flatMap(\.pictures)
            var points = [OfficePage.Line]()
            for sub in group.dropFirst() {
                let indent = min(3, max(0, sub.level - 2))
                let width = (art.isEmpty ? 64 : 37) - 2 * indent
                for (n, text) in Self.lines(sub.label, limit: width).enumerated() {
                    points.append(OfficePage.Line(text: text, indent: indent, marker: n == 0))
                }
            }
            let count = max(1, (points.count + 6) / 7, art.count)
            for page in 0..<count {
                let a = min(points.count, page * 7)
                let b = min(points.count, a + 7)
                let title = topic.label + (count > 1 ? "  ·  \(page+1)/\(count)" : "")
                try append(
                    OfficePage(
                        title: title, notes: page == 0 ? details : "",
                        points: Array(points[a..<b]), image: art.indices.contains(page) ? art[page] : nil))
            }
            current = end
        }
        if options.questions { try append(OfficePage(title: "Questions?", cover: true)) }
    }

    static func lines(_ value: String, limit: Int) -> [String] {
        var result = [String]()
        var row = ""
        var count = 0
        for c in value {
            let width = c.utf8.count > 1 ? 2 : 1
            if c.isNewline || count + width > limit {
                if !c.isNewline, let space = row.lastIndex(of: " "), space > row.startIndex,
                    row.distance(from: space, to: row.endIndex) < limit / 3
                {
                    result.append(String(row[..<space]))
                    row = String(row[row.index(after: space)...])
                    count = row.reduce(0) { $0 + ($1.utf8.count > 1 ? 2 : 1) }
                } else {
                    result.append(row)
                    row = ""
                    count = 0
                }
                if c.isNewline { continue }
            }
            if !row.isEmpty || !c.isWhitespace { row.append(c); count += width }
        }
        if !row.isEmpty { result.append(row) }
        return result
    }

    func output(_ format: OfficeFormat) throws -> ExchangeFile {
        let data: Data
        switch format {
        case .pptx: data = try powerPoint()
        case .ppt: data = try PowerPointBinary(self).file()
        case .odp: data = try openPresentation()
        default: throw MapError.invalidFile
        }
        return ExchangeFile(data: data, notices: format == .ppt ? notices.union([.fonts]) : notices)
    }
}

extension OfficeWriter {
    public static func presentation(
        _ file: MapFile, deck: SlideDeck, format: OfficeFormat, selection: IndexSet? = nil,
        options: OfficeOptions = OfficeOptions()
    ) throws -> ExchangeFile {
        guard format.presentation else { throw MapError.invalidFile }
        return try OfficeSlides(file, options: options, deck: deck, selection: selection).output(format)
    }
}
