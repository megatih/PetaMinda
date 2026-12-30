import Foundation

public enum SearchField: String, CaseIterable, Codable, Sendable {
    case all, title, notes, comments, links, web, email, files, attachments, audio, tags, icons, pictures
    case tasks, assignee, priority, completion, status, startDate, dueDate, resources
    public var dateField: Bool { self == .startDate || self == .dueDate }
    public var comparable: Bool { self == .priority || self == .completion || dateField }
}

public enum SearchOperation: String, CaseIterable, Codable, Sendable {
    case contains, startsWith, equals, notEqual, present, absent, atLeast, atMost
    public var ordered: Bool { self == .atLeast || self == .atMost }
}

public struct SearchRule: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var field: SearchField
    public var operation: SearchOperation
    public var value: String
    public init(_ field: SearchField, _ operation: SearchOperation, _ value: String = "") {
        id = UUID()
        self.field = field
        self.operation = operation
        self.value = value
    }
}

public enum FilterMode: String, CaseIterable, Codable, Sendable {
    case showParents, showChildren, hideParents, hideChildren
}

public struct MapSearch: Equatable, Codable, Sendable {
    public var text: String
    public var field = SearchField.all
    public var matchCase = false
    public var wholeWord = false
    public var regex = false
    public var rules = [SearchRule]()
    public var matchAny = false
    public var mode = FilterMode.showParents

    public init(_ text: String = "") { self.text = text }
    public var isEmpty: Bool { text.isEmpty && rules.isEmpty }
    var isValid: Bool {
        text.utf8.count <= 32_768 && rules.count <= 32 && Set(rules.map(\.id)).count == rules.count
            && rules.allSatisfy { $0.value.utf8.count <= 8192 }
    }
}

public struct SavedFilter: Identifiable, Equatable, Codable, Sendable {
    public var id = UUID()
    public var name: String
    public var search: MapSearch
    public init(name: String, search: MapSearch) { self.name = name; self.search = search }
}

public struct SearchHit: Identifiable, Equatable, Sendable {
    public let id: IdeaID
    public let field: SearchField
    public let text: String
}

public enum SearchError: LocalizedError, Equatable {
    case invalidPattern, tooComplex, noResults, invalidComparison
    public var errorDescription: String? {
        switch self {
        case .invalidPattern: "Enter a valid regular expression up to 512 bytes long."
        case .tooComplex: "This search took too long. Try a simpler pattern or fewer rules."
        case .invalidComparison: "Enter a number or a date in YYYY-MM-DD format for this rule."
        case .noResults: "No ideas match this filter."
        }
    }
}

private struct Pattern {
    let query: MapSearch
    let regex: NSRegularExpression?
    let options: String.CompareOptions
    let thresholds: [UUID: Double]
    init(_ query: MapSearch) throws {
        self.query = query
        var limits = [UUID: Double]()
        for rule in query.rules where rule.operation.ordered {
            guard rule.field.comparable else { throw SearchError.invalidComparison }
            if rule.field.dateField {
                let suffix = rule.operation == .atLeast ? " 00:00:00" : " 23:59:59"
                let stamp = rule.value.count == 10 ? rule.value + suffix : rule.value
                guard let time = ScheduleTime(stamp: stamp) else { throw SearchError.invalidComparison }
                limits[rule.id] = Double(time.seconds)
            } else {
                guard let limit = Double(rule.value), limit.isFinite else { throw SearchError.invalidComparison }
                limits[rule.id] = limit
            }
        }
        thresholds = limits
        options = query.matchCase ? [] : [.caseInsensitive, .diacriticInsensitive]
        if !query.text.isEmpty && (query.regex || query.wholeWord) {
            guard query.text.utf8.count <= 512 else { throw SearchError.invalidPattern }
            var pattern = query.regex ? query.text : NSRegularExpression.escapedPattern(for: query.text)
            if query.wholeWord { pattern = #"(?<![\p{L}\p{N}_])(?:"# + pattern + #")(?![\p{L}\p{N}_])"# }
            guard
                let expression = try? NSRegularExpression(
                    pattern: pattern, options: query.matchCase ? [] : .caseInsensitive)
            else { throw SearchError.invalidPattern }
            regex = expression
        } else {
            regex = nil
        }
    }
    func match(_ input: String) throws -> Bool {
        if let regex {
            let cutoff = ContinuousClock.now.advanced(by: .milliseconds(150))
            var found = false, timedOut = false
            regex.enumerateMatches(
                in: input, options: .reportProgress, range: NSRange(input.startIndex..., in: input)
            ) { match, status, stop in
                if match != nil { found = true; stop.pointee = true }
                if ContinuousClock.now >= cutoff || status.contains(.internalError) || Task.isCancelled {
                    timedOut = true
                    stop.pointee = true
                }
            }
            if timedOut { throw SearchError.tooComplex }
            return found
        }
        return input.range(of: query.text, options: options) != nil
    }
    func rule(_ clause: SearchRule, values: [String]) -> Bool {
        switch clause.operation {
        case .atMost, .atLeast:
            guard let limit = thresholds[clause.id] else { return false }
            return values.contains { value in
                let amount =
                    clause.field.dateField ? ScheduleTime(stamp: value).map { Double($0.seconds) } : Double(value)
                guard let amount else { return false }
                return clause.operation == .atMost ? amount <= limit : amount >= limit
            }
        case .absent: return values.isEmpty
        case .present: return !values.isEmpty
        case .contains: return values.contains { $0.range(of: clause.value, options: options) != nil }
        case .startsWith:
            return values.contains { $0.range(of: clause.value, options: options.union(.anchored)) != nil }
        case .equals, .notEqual:
            let equal = values.contains { $0.compare(clause.value, options: options) == .orderedSame }
            return clause.operation == .equals ? equal : !equal
        }
    }
}

extension MindMap {
    var filtersValid: Bool {
        savedFilters.count <= 256 && Set(savedFilters.map(\.id)).count == savedFilters.count
            && savedFilters.allSatisfy { !$0.name.isEmpty && $0.name.utf8.count <= 1024 && $0.search.isValid }
    }

    public func find(_ query: MapSearch) throws -> [SearchHit] {
        guard !query.isEmpty else { return [] }
        guard query.isValid else { throw SearchError.tooComplex }
        let index = try index()
        let pattern = try Pattern(query)
        let tags = Dictionary(uniqueKeysWithValues: self.tags.map { ($0.id, $0) })
        let pictures = Dictionary(grouping: self.pictures.filter { $0.owner != nil }, by: \.owner)
        var results = [SearchHit]()
        let cutoff = ContinuousClock.now.advanced(by: .seconds(4))
        for id in index.traversal {
            try Task.checkCancellation()
            guard ContinuousClock.now < cutoff else { throw SearchError.tooComplex }
            guard let slot = index.positions[id] else { continue }
            let idea = ideas[slot]
            func strings(_ field: SearchField) -> [String] {
                let content = idea.content
                let values: [String]
                switch field {
                case .title: values = [idea.title]
                case .notes: values = [content.note?.text ?? ""]
                case .comments: values = content.comments.flatMap { [$0.text, $0.author] }
                case .tags: values = content.tagIDs.compactMap { tags[$0] }.flatMap { [$0.name, $0.group] }
                case .icons: values = idea.icons.map { $0.hasPrefix("emoji:") ? String($0.dropFirst(6)) : $0 }
                case .tasks, .assignee, .priority, .completion, .status, .startDate, .dueDate, .resources:
                    guard let task = idea.task else { return [] }
                    switch field {
                    case .assignee: values = [task.assignee]
                    case .priority: values = [String(task.priority)]
                    case .completion: values = [String(format: "%g", task.progress)]
                    case .status: values = [task.status.name]
                    case .startDate: values = [task.start.stamp]
                    case .dueDate: values = [task.finish.stamp]
                    case .resources: values = task.resources.flatMap { [$0.name, $0.cost] }
                    default: values = [task.kind.rawValue, task.summary, task.notes]
                    }
                case .pictures:
                    values =
                        (idea.imageKey == nil ? [] : ["Image"])
                        + (pictures[id] ?? []).flatMap { image in
                            [image.caption.isEmpty ? "Picture" : image.caption, image.alternateText].compactMap {
                                $0
                            }
                        }
                case .links, .web, .email, .files, .attachments, .audio:
                    values = content.links.filter { link in
                        switch field {
                        case .web: link.kind == .web
                        case .email: link.kind == .email
                        case .files: link.kind == .file || link.kind == .child || link.kind == .unresolved
                        case .attachments: link.kind == .attachment
                        case .audio: link.kind == .audio
                        default: link.resourceKey == nil
                        }
                    }.flatMap { [$0.name, $0.address] }
                case .all: values = SearchField.allCases.dropFirst().flatMap(strings)
                }
                return values.filter { !$0.isEmpty }
            }
            if !query.rules.isEmpty {
                let test = { (rule: SearchRule) in pattern.rule(rule, values: strings(rule.field)) }
                if query.matchAny ? !query.rules.contains(where: test) : !query.rules.allSatisfy(test) { continue }
            }
            if query.text.isEmpty {
                results.append(SearchHit(id: id, field: .title, text: idea.title))
                continue
            }
            let fields = query.field == .all ? Array(SearchField.allCases.dropFirst()) : [query.field]
            for field in fields {
                if let value = try strings(field).first(where: pattern.match) {
                    results.append(SearchHit(id: id, field: field, text: value))
                    break
                }
            }
        }
        return results
    }

    public mutating func replaceTitles(
        _ search: String, with replacement: String, in ids: Set<IdeaID>, matchCase: Bool
    ) throws {
        guard !search.isEmpty else { return }
        let limit = 1_048_576
        guard search.utf8.count <= 32_768, replacement.utf8.count <= limit else { throw MapError.limitExceeded }
        let tree = try index()
        var budget = 32 * limit
        var edits = [(Int, String)]()
        for id in ids {
            guard let i = tree.positions[id] else { throw MapError.missingIdea }
            let first = ideas[i].title
            let options: String.CompareOptions = matchCase ? [] : [.caseInsensitive, .diacriticInsensitive]
            var next = ""
            var start = first.startIndex
            while let match = first.range(of: search, options: options, range: start..<first.endIndex),
                !match.isEmpty
            {
                let prefix = first[start..<match.lowerBound]
                guard next.utf8.count + prefix.utf8.count + replacement.utf8.count <= limit else {
                    throw MapError.limitExceeded
                }
                next += prefix
                next += replacement
                start = match.upperBound
            }
            if start == first.startIndex { continue }
            next += first[start...]
            budget -= next.utf8.count
            guard budget >= 0, next.utf8.count <= limit else { throw MapError.limitExceeded }
            if next != first { edits.append((i, next)) }
        }
        for (slot, title) in edits {
            ideas[slot].title = title
            ideas[slot].labelRuns = nil
            ideas[slot].richTitle = nil
        }
    }
}

extension MapFile {
    public func revealing(_ ids: Set<IdeaID>) throws -> MapFile {
        guard !ids.isEmpty else { return self }
        var result = self
        try result.map.setHidden(false, ids: ids)
        return result
    }

    /// The derived graph is disposable. Turning a detached branch into a
    /// temporary box preserves its readable title when there is no visible edge.
    public func filter(_ ids: Set<IdeaID>, mode: FilterMode) throws -> MapFile {
        let tree = try map.index()
        let related: Set<IdeaID>
        switch mode {
        case .showParents, .hideParents: related = ids.union(tree.ancestors(of: ids))
        case .showChildren, .hideChildren: related = tree.descendants(of: ids)
        }
        let excluded: Set<IdeaID>
        switch mode {
        case .showParents, .showChildren: excluded = Set(tree.traversal).subtracting(related)
        case .hideParents, .hideChildren: excluded = related.intersection(tree.traversal)
        }
        guard excluded.count < map.ideas.count else { throw SearchError.noResults }
        var view = self
        for i in view.map.ideas.indices {
            let id = map.ideas[i].id
            if excluded.contains(id) { continue }
            var item = map.ideas[i]
            item.collapsed = false
            item.isHidden = false
            if let parent = item.parent, excluded.contains(parent) {
                item.parent = nil
                item.incomingID = nil
                item.guides = []
                if item.kind == .branch {
                    item.kind = .box
                    item.size = CGSize(width: max(100, min(320, CGFloat(item.title.count) * 10 + 20)), height: 52)
                }
            }
            view.map.ideas[i] = item
        }
        view.map.discard(excluded)
        view.map.pictures.removeAll { $0.owner == nil }
        return view
    }
}
