import CoreGraphics
import Foundation
import MindaCore
import MindaRender

public enum OfficeFormat: String, Sendable, CaseIterable {
    case docx, doc, odt, xlsx, xls, ods, pptx, ppt, odp
    public var presentation: Bool { self == .pptx || self == .ppt || self == .odp }
}
public struct OfficeOptions: Equatable, Sendable {
    public var includeNotes = true
    public var overview = true
    public var center = false
    public var pictures = true
    public var contents = false
    public var numbered = false
    public var indented = false
    public var pageNumbers = true
    public var headingFont = "Avenir Next"
    public var bodyFont = "Helvetica Neue"
    public var floating = true
    public var deck: UUID?
    public var questions = false
    public var cover = true
    public var transition = OfficeTransition.none
    public var theme = OfficeTheme.coast
    public var project = true
    public var finance = false
    public var spaced = false
    public var nested = true
    public init() {}
}

struct OfficeImage {
    let data: Data
    let size: CGSize
    let description: String
    init(_ image: CGImage, description: String) throws {
        self.data = try MapImage.encode(image)
        self.size = CGSize(width: image.width, height: image.height)
        self.description = description
    }
    func fit(width: CGFloat, height: CGFloat) -> CGSize {
        let scale = min(width / size.width, height / size.height)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }
}
struct OfficeTopic {
    let idea: Idea
    let level: Int
    let serial: Int
    let number: String
    let notes: String
    var pictures = [OfficeImage]()
    var label: String { idea.title.isEmpty ? "Untitled" : idea.title }
}

struct OfficeReport {
    var topics = [OfficeTopic]()
    var notices: Set<ExchangeNotice> = [.office]
    let options: OfficeOptions
    var title: String { topics.first?.label ?? "Untitled" }
    var pictureCount: Int { topics.reduce(0) { $0 + $1.pictures.count } }
    init(_ file: MapFile, options: OfficeOptions, includePictures: Bool) throws {
        try Task.checkCancellation()
        try file.validate()
        let graph = try file.map.index()
        guard graph.traversal.count <= 50_000 else { throw MapError.limitExceeded }
        guard [options.headingFont, options.bodyFont].allSatisfy({ !$0.isEmpty && $0.utf8.count <= 256 }) else {
            throw MapError.invalidFile
        }
        self.options = options
        var counters = [Int]()
        var remaining = 128 * 1024 * 1024
        var art = [IdeaID: [(String, String?)]]()
        let first = graph.roots.first
        for picture in file.map.pictures {
            if let key = picture.owner ?? first {
                art[key, default: []].append((picture.key, picture.alternateText))
            }
        }
        var skipped = Set<IdeaID>()
        var extraRoot = false
        for id in graph.traversal {
            try Task.checkCancellation()
            guard let i = graph.positions[id], let level = graph.depth[id] else { throw MapError.invalidGraph }
            let idea = file.map.ideas[i]
            if !options.floating, id != first, idea.parent.map(skipped.contains) ?? true {
                skipped.insert(id); continue
            }
            if idea.collapsed || idea.isHidden { notices.insert(.hidden) }
            if idea.content.links.contains(where: {
                $0.kind == .file || $0.kind == .child || $0.kind == .unresolved
            }) {
                notices.insert(.localLinks)
            }
            if idea.content.links.contains(where: { $0.resourceKey != nil }) { notices.insert(.attachments) }
            if idea.parent == nil { extraRoot = id != first }
            let depth = min(level + (extraRoot ? 1 : 0), 9)
            if level > depth || (extraRoot && level == 9) { notices.insert(.levels) }
            while counters.count > depth { counters.removeLast() }
            while counters.count < depth { counters.append(0) }
            if depth > 0 { counters[depth - 1] += 1 }
            var record = OfficeTopic(
                idea: idea, level: depth, serial: topics.count + 1,
                number: counters.map(String.init).joined(separator: "."),
                notes: options.includeNotes ? idea.content.note?.text ?? "" : "")
            if includePictures {
                if id == first && options.overview {
                    var view = file
                    view.map.hiddenDetails = Set(DetailKind.allCases)
                    if !options.floating && graph.roots.count > 1 {
                        try view.map.remove(Set(graph.roots.dropFirst()))
                    }
                    let image = try MapPreview(view, longestSide: 2200).image()
                    record.pictures.append(try OfficeImage(image, description: "Map overview"))
                }
                var keys = [(String, String?)]()
                if let key = idea.imageKey, (id == first ? options.center : options.pictures) {
                    keys.append((key, nil))
                }
                if options.pictures { keys.append(contentsOf: art[id] ?? []) }
                for (key, alternative) in keys {
                    try Task.checkCancellation()
                    guard let data = file.resources[key],
                        let image = MapImage.decode(data, longestSide: 1536, legacy: key.hasPrefix("data/"))
                    else { notices.insert(.incomplete); continue }
                    let caption =
                        key == idea.imageKey && id == first
                        ? "Map center" : "Illustration for " + String(record.label.prefix(150))
                    record.pictures.append(
                        try OfficeImage(
                            image, description: (alternative?.isEmpty == false ? alternative : nil) ?? caption))
                }
            }
            remaining -= record.label.utf8.count + record.notes.utf8.count
            remaining -= record.pictures.reduce(0) { $0 + $1.data.count }
            guard remaining >= 0 else { throw MapError.limitExceeded }
            topics.append(record)
        }
    }
}

public enum OfficeWriter {
    public static func document(_ file: MapFile, format: OfficeFormat, options: OfficeOptions = OfficeOptions())
        throws -> ExchangeFile
    {
        if format.presentation { return try OfficeSlides(file, options: options).output(format) }
        if format == .xlsx || format == .ods || format == .xls {
            let sheet = try OfficeSheet(file, options: options)
            let data = try format == .xlsx ? sheet.xlsx() : (format == .xls ? sheet.xls() : sheet.ods())
            return ExchangeFile(data: data, notices: sheet.notices)
        }
        var report = try OfficeReport(file, options: options, includePictures: format != .doc)
        let data: Data
        switch format {
        case .xlsx, .xls, .ods, .pptx, .ppt, .odp: throw MapError.unsupportedVersion
        case .docx: data = try report.wordDocument()
        case .odt: data = try report.openDocumentText()
        case .doc:
            report.notices.formUnion([.legacyOffice, .labels])
            data = try report.binaryWord()
        }
        try Task.checkCancellation()
        return ExchangeFile(data: data, notices: report.notices)
    }
}
