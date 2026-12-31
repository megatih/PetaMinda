import Foundation
import MindaCore
import MindaRender

public enum ExampleField: String, Codable, CaseIterable, Identifiable, Sendable {
    case learning, business, science, technology, earth, health, growth, projects, creative, money, society, living
    public var id: Self { self }
    public var title: String {
        switch self {
        case .learning: "Education"
        case .business: "Business"
        case .science: "Science"
        case .technology: "Technology"
        case .earth: "Environment"
        case .health: "Health"
        case .growth: "Personal development"
        case .projects: "Project management"
        case .creative: "Creative work"
        case .money: "Economics"
        case .society: "Society"
        case .living: "Lifestyle"
        }
    }
}

/// The index holds text and instructions only. Loading a catalog never decodes
/// a large image or creates a Metal device.
public struct ExampleCatalog: Sendable {
    public let topics: [ExampleTopic]
    private let index: [String: String]

    public static func bundled() throws -> Self {
        let topics = try ExampleField.allCases.flatMap { field in
            try decode(source(field), for: field)
        }
        guard Set(topics.map(\.art)) == Set(ExampleIllustration.allCases),
            Set(topics.map(\.title)).count == topics.count,
            Set(topics.map(\.purpose)).count == topics.count
        else { throw MapError.invalidFile }
        let index = Dictionary(uniqueKeysWithValues: topics.map { ($0.id, normalize($0.searchText)) })
        return Self(topics: topics, index: index)
    }

    public func results(in field: ExampleField? = nil, query: String = "") -> [ExampleTopic] {
        let words = Self.normalize(query).split(whereSeparator: \.isWhitespace)
        return topics.filter { topic in
            guard field == nil || topic.field == field, let corpus = index[topic.id] else { return false }
            return words.allSatisfy { corpus.contains($0) }
        }
    }

    private static func normalize(_ text: String) -> String {
        text.folding(
            options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en")
        )
    }

    package static func source(_ field: ExampleField) throws -> Data {
        try ExampleResources.read(field.rawValue, extension: "json", limit: 2_097_152)
    }

    package static func decode(_ data: Data, for field: ExampleField) throws -> [ExampleTopic] {
        guard (1...2_097_152).contains(data.count) else { throw MapError.limitExceeded }
        let topics = try JSONDecoder().decode([ExampleTopic].self, from: data)
        guard topics.count == 5, Set(topics.map(\.id)).count == 5,
            topics.filter(\.featured).count == 1,
            topics.allSatisfy({ $0.field == field && $0.valid })
        else { throw MapError.invalidFile }
        return topics
    }
}

public struct ExampleTopic: Decodable, Sendable, Identifiable {
    public let id: String
    public let field: ExampleField
    public let art: ExampleIllustration
    public let title: String
    public let center: String
    public let use: String
    public let activity: String
    public let reuse: String
    public let views: [String]
    let refs: [ExampleSource]
    let links: [ExampleRelationship]
    let work: [ExampleWork]
    public var features: [String] {
        var labels = [String]()
        if hasWorksheet { labels.append("Worksheet") }
        if sections.contains(where: { $0.object != nil }) { labels.append("3D objects") }
        if views.contains("Radial Map") { labels.append("Sectors") }
        if taskCount > 0 { labels += ["Tasks", "Milestones", "Dependencies"] }
        if presentation != nil { labels.append("Speaker notes") }
        if sections.contains(where: { $0.sketch != nil }) { labels.append("Sketch") }
        if sections.contains(where: { $0.comment != nil }) { labels.append("Comments") }
        if sections.contains(where: { $0.tag != nil }) { labels.append("Tags") }
        if sections.contains(where: { $0.items.contains { $0.decision == true } }) {
            labels.append("Decision shapes")
        }
        if views.contains("Brainstorm") { labels += ["Cards", "Boundaries"] }
        if !refs.isEmpty { labels.append("Sources") }
        return labels + ["Icons", "Branch artwork", "Relationships", "Notes"]
    }
    public let purpose: String
    public let alt: String
    public let intro: String
    public let insight: String
    let composition: ExampleComposition
    let palette: String
    let typography: String
    let profile: Int
    let sections: [ExampleSection]
    let presentation: String?
    public var featured: Bool { art.featured }
    public var branchCount: Int { sections.reduce(0) { $0 + $1.branchCount } }
    public var taskCount: Int { work.count }
    public var slideCount: Int { presentation == nil ? 0 : sections.count + 2 }
    public var hasWorksheet: Bool { sections.contains { $0.sheet != nil } }
    public var colorName: String { palette }
    var searchText: String {
        let content = [field.title, title, center, purpose, alt, intro, insight, use, activity, reuse]
        let names = work.map(\.owner) + refs.map(\.title) + links.map(\.why)
        return (content + features + views + names + sections.map(\.searchText)).joined(separator: " ")
    }
    var valid: Bool {
        guard id == art.rawValue, title.isCopy(maxBytes: 95), purpose.isCopy(), intro.isCopy(), alt.isCopy(),
            insight.isCopy(), insight != purpose, insight != intro,
            center.isCopy(), use.isCopy(), reuse.isCopy(), activity.isCopy(), !views.isEmpty,
            Set(views).count == views.count, views.allSatisfy({ $0.isCopy() }),
            refs.allSatisfy({ $0.title.isCopy() && $0.link.externalURL != nil }),
            views.contains("Presentation") == (presentation != nil),
            views.contains("Time Map") == !work.isEmpty,
            (3...9).contains(sections.count), Set(sections.map(\.label)).count == sections.count,
            DesignCatalog.colors.contains(where: { $0.name == palette }),
            DesignCatalog.types.contains(where: { $0.name == typography }),
            (1...3).contains(profile), presentation?.isCopy() != false
        else { return false }
        guard branchCount > 0 else { return false }
        let nodes = 1...branchCount
        guard links.count == 2, Set(links.map { [$0.source, $0.target].sorted() }).count == links.count,
            links.allSatisfy({
                nodes.contains($0.source) && nodes.contains($0.target) && $0.source != $0.target && $0.why.isCopy()
            })
        else { return false }
        for section in sections {
            guard section.valid else { return false }
            if section.sheet != nil && (try? section.worksheet()) == nil { return false }
        }
        // Recipes list work in dependency order, independently of reading order.
        var ends = [Int: ScheduleTime]()
        for task in work {
            guard nodes.contains(task.node), ends[task.node] == nil, let range = task.interval,
                task.owner.isCopy(maxBytes: 96), task.resource.isCopy(), task.notes.isCopy(),
                Set(task.after).count == task.after.count,
                task.after.allSatisfy({ id in ends[id].map { $0 <= range.lowerBound } == true })
            else { return false }
            ends[task.node] = range.upperBound
        }
        return (18...83).contains(branchCount) && (field != .projects || taskCount >= 4)
    }
}

struct ExampleSection: Decodable, Sendable {
    let label: String
    let note: String
    let object: SpatialObject?
    let sketch: ExampleSketch?
    let finish: String?
    let tag: String?
    let comment: String?
    let items: [ExampleBranch]
    let sheet: [[String]]?

    func worksheet() throws -> GridSheet? {
        guard let rows = sheet else { return nil }
        guard object == nil, sketch == nil, (2...8).contains(rows.count), let width = rows.first?.count,
            (2...4).contains(width),
            rows.allSatisfy({ $0.count == width })
        else { throw MapError.invalidFile }
        var grid = GridSheet(name: label, rows: rows.count, columns: width)
        for (i, row) in rows.enumerated() {
            for (j, value) in row.enumerated() {
                guard value.isCopy(maxBytes: 96) else { throw MapError.invalidFile }
                grid[i, j] = value
            }
        }
        guard grid.values().allSatisfy({ row in row.allSatisfy { !$0.hasPrefix("#") } })
        else { throw MapError.invalidFile }
        return grid
    }
    var branchCount: Int { 1 + items.reduce(0) { $0 + $1.count } }
    var searchText: String {
        ([label, note, tag ?? "", comment ?? ""] + items.map(\.searchText)).joined(separator: " ")
    }
    var valid: Bool {
        label.isCopy(maxBytes: 80) && note.isCopy() && (2...11).contains(items.count)
            && (sketch == nil || object == nil) && (finish.map { BranchFinish(rawValue: $0) != nil } ?? true)
            && items.allSatisfy { $0.valid(depth: 2) }
    }
}

struct ExampleBranch: Decodable, Sendable {
    let label: String
    let icon: MapMarker?
    let box: Bool?
    let decision: Bool?
    let importance: CGFloat?
    let children: [Self]?
    var count: Int { 1 + (children?.reduce(0) { $0 + $1.count } ?? 0) }
    var searchText: String { ([label] + (children?.map(\.searchText) ?? [])).joined(separator: " ") }
    func valid(depth: Int) -> Bool {
        guard importance.map({ (0.1...10).contains($0) }) != false, depth <= 5, label.isCopy(maxBytes: 110) else {
            return false
        }
        guard let children else { return true }
        return (1...10).contains(children.count) && children.allSatisfy { $0.valid(depth: depth + 1) }
    }
}

struct ExampleSource: Decodable, Sendable {
    let title: String
    let url: String
    var link: MapLink { MapLink(name: title, kind: .web, address: url) }
}

/// The root is zero. Every other endpoint uses the original depth-first reading order.
struct ExampleRelationship: Decodable, Sendable {
    let source: Int
    let target: Int
    let why: String
}

struct ExampleWork: Decodable, Sendable {
    let node: Int
    let resource: String
    let notes: String
    let owner: String
    let starts: String
    let ends: String
    /// Work and connections share preorder indices. Those indices never become document IDs.
    let after: [Int]
    var interval: ClosedRange<ScheduleTime>? {
        guard let first = ScheduleTime(stamp: starts), let last = ScheduleTime(stamp: ends), last >= first
        else { return nil }
        return first...last
    }
}

private extension String {
    func isCopy(maxBytes: Int = 2048) -> Bool {
        (1...maxBytes).contains(utf8.count) && self == trimmingCharacters(in: .whitespacesAndNewlines)
            && !unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
    }
}
