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
    public let purpose: String
    public let alt: String
    public let intro: String
    let composition: ExampleComposition
    let palette: String
    let typography: String
    let profile: Int
    let sections: [ExampleSection]
    let presentation: String?
    public var featured: Bool { art.featured }
    public var branchCount: Int { sections.reduce(0) { $0 + $1.branchCount } }
    public var taskCount: Int { sections.filter { $0.work != nil }.count }
    public var slideCount: Int { presentation == nil ? 0 : sections.count + 2 }
    public var hasWorksheet: Bool { sections.contains { $0.sheet != nil } }
    public var colorName: String { palette }
    var searchText: String {
        ([field.title, title, purpose, alt, intro, presentation ?? ""] + sections.map(\.searchText)).joined(
            separator: " ")
    }
    var valid: Bool {
        guard id == art.rawValue, title.isCopy(maxBytes: 95), purpose.isCopy(), intro.isCopy(), alt.isCopy(),
            (4...9).contains(sections.count), Set(sections.map(\.label)).count == sections.count,
            DesignCatalog.colors.contains(where: { $0.name == palette }),
            DesignCatalog.types.contains(where: { $0.name == typography }),
            (1...3).contains(profile), presentation?.isCopy() != false
        else { return false }
        for (index, section) in sections.enumerated() {
            guard section.valid else { return false }
            if section.sheet != nil && (try? section.worksheet()) == nil { return false }
            if let work = section.work {
                guard let range = work.interval, work.owner.isCopy(maxBytes: 96),
                    Set(work.after).count == work.after.count
                else { return false }
                for dependency in work.after {
                    guard dependency > 0, dependency <= index,
                        let previous = sections[dependency - 1].work?.interval,
                        previous.upperBound <= range.lowerBound
                    else { return false }
                }
            }
        }
        return (18...83).contains(branchCount) && (field != .projects || taskCount >= 4)
    }
}

struct ExampleSection: Decodable, Sendable {
    let label: String
    let note: String
    let object: SpatialObject?
    let items: [ExampleBranch]
    let work: ExampleWork?
    let sheet: [[String]]?

    func worksheet() throws -> GridSheet? {
        guard let rows = sheet else { return nil }
        guard object == nil, (2...8).contains(rows.count), let width = rows.first?.count, (2...4).contains(width),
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
        ([label, note, work?.owner ?? ""] + items.map(\.searchText)).joined(separator: " ")
    }
    var valid: Bool {
        label.isCopy(maxBytes: 80) && note.isCopy() && (2...11).contains(items.count)
            && items.allSatisfy { $0.valid(depth: 2) }
    }
}

struct ExampleBranch: Decodable, Sendable {
    let label: String
    let icon: MapMarker?
    let box: Bool?
    let children: [Self]?
    var count: Int { 1 + (children?.reduce(0) { $0 + $1.count } ?? 0) }
    var searchText: String { ([label] + (children?.map(\.searchText) ?? [])).joined(separator: " ") }
    func valid(depth: Int) -> Bool {
        guard depth <= 5, label.isCopy(maxBytes: 110) else { return false }
        guard let children else { return true }
        return (1...10).contains(children.count) && children.allSatisfy { $0.valid(depth: depth + 1) }
    }
}

struct ExampleWork: Decodable, Sendable {
    let owner: String
    let starts: String
    let ends: String
    /// One-based section numbers keep the English recipes independent of document IDs.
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
