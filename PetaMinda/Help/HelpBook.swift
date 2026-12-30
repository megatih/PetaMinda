import Foundation

nonisolated enum HelpSection: String, CaseIterable {
    case gettingStarted = "Getting Started"
    case editing = "Editing"
    case workspaces = "Workspaces"
    case files = "Working with Files"
    case support = "Support"
}

nonisolated struct HelpKey: Identifiable {
    var id: String { shortcut }
    let shortcut: String
    let action: String
    var spoken: String {
        var description = shortcut
        for (symbol, word) in [
            ("⌃", "Control "), ("⌥", "Option "), ("⇧", "Shift "), ("⌘", "Command "),
            ("→", "Right Arrow"), ("←", "Left Arrow"), ("↑", "Up Arrow"), ("↓", "Down Arrow"),
            ("?", "Question Mark"), ("/", "Slash"), ("\\", "Backslash"), ("=", "Equals"), ("-", "Minus"),
            (".", "Period"),
            ("[", "Left Bracket"), ("]", "Right Bracket"), (",", "Comma"),
        ] {
            description = description.replacingOccurrences(of: symbol, with: word)
        }
        return description
    }
    init(_ shortcut: String, _ action: String) {
        self.shortcut = shortcut
        self.action = action
    }
}

nonisolated struct HelpPart {
    let heading: String
    let text: String
    init(_ heading: String, _ text: String) {
        self.heading = heading
        self.text = text
    }
}

nonisolated struct HelpTopic: Identifiable {
    let id: String
    let section: HelpSection
    let title: String
    let symbol: String
    let summary: String
    let parts: [HelpPart]
    let keys: [HelpKey]
    let related: [String]
    let tags: String
    init(
        _ id: String, _ section: HelpSection, _ title: String, _ symbol: String, _ summary: String,
        _ parts: [HelpPart], keys: [HelpKey] = [], related: [String], tags: String = ""
    ) {
        self.id = id
        self.section = section
        self.title = title
        self.symbol = symbol
        self.summary = summary
        self.parts = parts
        self.keys = keys
        self.related = related
        self.tags = tags
    }
    init(
        _ mode: Workspace, _ summary: String, _ parts: [HelpPart], keys: [HelpKey] = [], related: [String],
        tags: String = ""
    ) {
        self.init(
            mode.rawValue, .workspaces, mode.name, mode.symbol, summary, parts, keys: keys, related: related,
            tags: tags)
    }
}

/// Store a compact, in-memory index. Nothing from open files or search
/// terms is included in the help book or saved to preferences.
nonisolated struct HelpBook {
    static let standard = HelpBook(topics: basics + editing + modes + sharing + support)
    let topics: [HelpTopic]
    private let terms: [Entry]
    private struct Entry {
        let title: String
        let keywords: String
        let body: String
    }
    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
    }
    private init(topics: [HelpTopic]) {
        self.topics = topics
        terms = topics.map { item in
            let fields =
                item.parts.flatMap { [$0.heading, $0.text] }
                + item.keys.flatMap { [$0.action, $0.shortcut, $0.spoken] }
            let keywords = Self.normalized(item.summary + " " + item.tags)
            return Entry(
                title: Self.normalized(item.title), keywords: keywords,
                body: Self.normalized(fields.joined(separator: " ")))
        }
    }
    subscript(_ id: String) -> HelpTopic? { topics.first { $0.id == id } }
    func matches(_ query: String) -> [HelpTopic] {
        let normalized = Self.normalized(query.trimmingCharacters(in: .whitespacesAndNewlines))
        let words = normalized.split(whereSeparator: \.isWhitespace).map(String.init)
        if words.isEmpty { return topics }
        var scores = [(index: Int, score: Int)]()
        for (index, entry) in terms.enumerated() {
            var score = entry.title == normalized ? 100 : 0
            for word in words {
                if entry.title.contains(word) {
                    score += 6
                } else if entry.keywords.contains(word) {
                    score += 3
                } else if entry.body.contains(word) {
                    score += 1
                } else {
                    score = 0; break
                }
            }
            if score > 0 { scores.append((index, score)) }
        }
        return scores.sorted { $0.score > $1.score }.map { topics[$0.index] }
    }
}

nonisolated struct HelpLocation {
    private(set) var id = "start"
    private var previous = [String]()
    private var next = [String]()
    var hasBack: Bool { !previous.isEmpty }
    var hasForward: Bool { !next.isEmpty }

    mutating func visit(_ id: String) {
        guard self.id != id else { return }
        if previous.count == 100 { previous.removeFirst() }
        previous.append(self.id)
        self.id = id
        next = []
    }
    mutating func back() {
        guard let entry = previous.popLast() else { return }
        next.append(id)
        id = entry
    }
    mutating func forward() {
        guard let entry = next.popLast() else { return }
        previous.append(id)
        id = entry
    }
}

nonisolated enum LocalLicense: String, CaseIterable, Identifiable {
    case source = "GPL 3.0"
    case artwork = "CC BY-SA 4.0"
    case archive = "ZIPFoundation"
    var id: Self { self }
    var reference: String {
        switch self {
        case .source: "GNU General Public License"
        case .artwork: "Attribution-ShareAlike"
        case .archive: "MIT License"
        }
    }
    func text() throws -> String {
        let resource =
            switch self {
            case .source: "LICENSE"
            case .artwork: "CC-BY-SA-4.0.txt"
            case .archive: "ZIPFoundation.txt"
            }
        guard let url = Bundle.main.url(forResource: resource, withExtension: nil) else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        return try String(contentsOf: url, encoding: .utf8)
    }
}
