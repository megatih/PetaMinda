import Foundation

public struct SlideDeck: Codable, Equatable, Sendable, Identifiable {
    public private(set) var id: UUID
    public var name: String
    public var notes = ""
    public var author = ""
    public var settings: DeckSettings
    public var slides: [MapSlide]
    public init(name: String, settings: DeckSettings = DeckSettings(), slides: [MapSlide] = []) {
        id = UUID()
        self.name = name
        self.settings = settings
        self.slides = slides
    }
    public func copied(name: String) -> Self {
        var copy = self
        copy.id = UUID()
        copy.name = name
        copy.slides = slides.map { $0.duplicate() }
        return copy
    }
    func validate(ideas: [IdeaID: Int]) throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, name.utf8.count <= 8192,
            author.utf8.count <= 8192, notes.utf8.count <= 1_048_576
        else { throw PresentationError.invalidName }
        try settings.validate()
        var seen = Set<UUID>()
        for slide in slides { try slide.validate(seen: &seen, ideas: ideas) }
    }

    private func check(_ selection: IndexSet) throws {
        guard let first = selection.first, first >= 0, let last = selection.last, last < slides.count else {
            throw PresentationError.invalidSelection
        }
    }
    public mutating func insert(_ new: [MapSlide], at index: Int) throws {
        guard !new.isEmpty, (0...slides.count).contains(index),
            Set(new.map(\.id)).count == new.count, Set(slides.map(\.id)).isDisjoint(with: new.map(\.id))
        else { throw PresentationError.invalidSelection }
        slides.insert(contentsOf: new, at: index)
    }
    public mutating func remove(_ selection: IndexSet) throws {
        try check(selection)
        slides = slides.enumerated().compactMap { selection.contains($0.offset) ? nil : $0.element }
    }
    /// Destination is a slot in the original ordering, before removing the selection.
    public mutating func move(_ selection: IndexSet, to target: Int) throws {
        try check(selection)
        guard (0...slides.count).contains(target) else { throw PresentationError.invalidSelection }
        let chosen = selection.map { slides[$0] }
        let index = target - selection.count(in: 0..<target)
        try remove(selection)
        slides.insert(contentsOf: chosen, at: index)
    }
    @discardableResult
    public mutating func group(_ selection: IndexSet) throws -> UUID {
        try check(selection)
        let combined = try MapSlide.combining(selection.map { slides[$0] })
        let slot = selection.first ?? 0
        try remove(selection)
        slides.insert(combined, at: slot)
        return combined.id
    }
    public mutating func ungroup(_ selection: IndexSet) throws {
        try check(selection)
        slides = slides.enumerated().flatMap {
            selection.contains($0.offset) ? $0.element.separated : [$0.element]
        }
    }

    public mutating func complete(with suggestions: [MapSlide], reorder: Bool) throws {
        var known = Set(slides.flatMap(\.targets))
        var rank = [IdeaID: Int]()
        var missing = [MapSlide]()
        for candidate in suggestions {
            let targets = candidate.targets.filter { key in
                if rank[key] == nil { rank[key] = rank.count }
                return known.insert(key).inserted
            }
            if !targets.isEmpty { missing.append(MapSlide(group: targets)) }
        }
        if !missing.isEmpty { try insert(missing, at: slides.endIndex) }
        if reorder {
            func order(_ slide: MapSlide) -> Int {
                if slide.overview { return -1 }
                return slide.targets.compactMap { rank[$0] }.min() ?? Int.max
            }
            slides = slides.map { (order($0), $0) }.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }
}

extension GraphIndex {
    /// Work in graph order, not storage order. Exclude intentionally hidden
    /// subtrees even when the user asks to include folded descendants.
    public func slides(_ order: SlideOrder, from selection: Set<IdeaID>? = nil, includingFolded: Bool = false)
        throws -> [MapSlide]
    {
        let presented = includingFolded ? traversal.filter { !hidden.contains($0) } : visible
        var ids = presented
        if let selection {
            guard !selection.isEmpty, selection.isSubset(of: presented) else { throw MapError.missingIdea }
            let chosen = descendants(of: selection)
            ids = ids.filter(chosen.contains)
        }
        let keys = Set(ids)
        var levels = [IdeaID: Int]()
        for id in ids {
            if let parent = parents[id], keys.contains(parent) {
                levels[id] = (levels[parent] ?? 0) + 1
            } else {
                levels[id] = 0
            }
        }
        switch order {
        case .branches: return ids.map { MapSlide($0) }
        case .mainFirst:
            let upper = ids.filter { levels[$0, default: 0] <= 1 }
            return (upper + ids.filter { levels[$0, default: 0] > 1 }).map { MapSlide($0) }
        case .twoLevels: return ids.compactMap { levels[$0, default: 0] <= 2 ? MapSlide($0) : nil }
        case .mainGroups:
            var result = [MapSlide]()
            var branch = [IdeaID]()
            for id in ids {
                let level = levels[id, default: 0]
                if level <= 1 && !branch.isEmpty {
                    result.append(MapSlide(group: branch))
                    branch.removeAll(keepingCapacity: true)
                }
                if level == 0 { result.append(MapSlide(id)) } else { branch.append(id) }
            }
            if !branch.isEmpty { result.append(MapSlide(group: branch)) }
            return result
        }
    }
}
