import Foundation

extension SlideDeck {
    /// Use the first occurrence of an idea as a landmark. A repeat is a
    /// deliberate cue, so leave it and all other existing slides in place.
    public mutating func fillGaps(with suggestions: [MapSlide]) {
        var first = [IdeaID: Int]()
        for (slot, slide) in slides.enumerated() {
            for id in slide.targets where first[id] == nil { first[id] = slot }
        }
        var known = Set(first.keys)
        var before = [Int: [MapSlide]]()
        var after = [Int: [MapSlide]]()
        var prior: Int?
        var prefix = [MapSlide]()
        for suggestion in suggestions {
            let existing = suggestion.targets.compactMap { first[$0] }
            if let next = existing.first, prior == nil, !prefix.isEmpty {
                before[next] = prefix
                prefix.removeAll()
            }
            if let latest = existing.last { prior = latest }
            let missing = suggestion.targets.filter { known.insert($0).inserted }
            guard !missing.isEmpty else { continue }
            let cue = MapSlide(group: missing)
            if let prior { after[prior, default: []].append(cue) } else { prefix.append(cue) }
        }
        guard !after.isEmpty || !before.isEmpty else { slides += prefix; return }
        var next = [MapSlide]()
        for (index, existing) in slides.enumerated() {
            if let items = before[index] { next += items }
            next.append(existing)
            if let items = after[index] { next += items }
        }
        slides = next
    }

    /// Reorder only the slides the author has already made. Leave existing
    /// groups intact. When grouping, a repeated idea begins a fresh cue.
    public mutating func arrange(like suggestions: [MapSlide], combine: Bool = false) throws {
        var rank = [IdeaID: Int]()
        var group = [IdeaID: Int]()
        for (slot, candidate) in suggestions.enumerated() {
            for id in candidate.targets where rank[id] == nil {
                rank[id] = rank.count
                group[id] = slot
            }
        }
        func offset(_ cue: MapSlide) -> Int {
            cue.overview ? -1 : cue.targets.compactMap { rank[$0] }.min() ?? .max
        }
        let ordered = slides.map { (offset($0), $0) }.sorted { $0.0 < $1.0 }.map(\.1)
        guard combine else { slides = ordered; return }
        var merged = [MapSlide]()
        var run = [MapSlide]()
        var ids = Set<IdeaID>()
        var current: Int?
        func flush() throws {
            if run.count > 1 {
                merged.append(try MapSlide.combining(run))
            } else if let only = run.first {
                merged.append(only)
            }
            ids.removeAll(keepingCapacity: true)
            run.removeAll(keepingCapacity: true)
        }
        for cue in ordered {
            guard cue.targets.count == 1, let id = cue.targets.first, let slot = group[id] else {
                try flush()
                merged.append(cue)
                continue
            }
            if slot != current || ids.contains(id) { try flush() }
            current = slot
            ids.insert(id)
            run.append(cue)
        }
        try flush()
        slides = merged
    }
}
