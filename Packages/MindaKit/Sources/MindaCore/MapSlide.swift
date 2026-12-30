import Foundation

public struct MapSlide: Codable, Equatable, Sendable, Identifiable {
    public private(set) var id: UUID
    public private(set) var targets: [IdeaID]
    public var style: SlideStyle
    public var overview: Bool { targets.isEmpty }

    // Keep a flat record so ungrouping gives each idea back its own identity,
    // notes, framing, and timing without recursive document structures.
    private struct Individual: Codable, Equatable, Sendable {
        let id: UUID
        let idea: IdeaID
        let style: SlideStyle
    }
    private var individuals: [Individual]?

    public init(_ idea: IdeaID?, style: SlideStyle = SlideStyle()) {
        self.id = UUID()
        self.targets = [idea].compactMap { $0 }
        self.style = style
    }
    public init(group: [IdeaID], style: SlideStyle = SlideStyle()) {
        self.id = UUID()
        self.targets = group
        self.style = style
    }

    public func title(in map: MindMap, tree: GraphIndex) -> String {
        if overview { return "Overview" }
        let names = targets.prefix(3).compactMap { tree.positions[$0] }.map { map.ideas[$0].title }
        let label = names.map { $0.isEmpty ? "Untitled" : $0 }.joined(separator: " · ")
        return targets.count > 3 ? label + " +\(targets.count-3)" : label
    }
    public func audio(in map: MindMap, tree: GraphIndex, includeMuted: Bool = false) -> [MapLink] {
        let attached = targets.compactMap { tree.positions[$0] }.flatMap { map.ideas[$0].content.links }
            .filter { $0.kind == .audio }
        return orderedAudio(attached, includeMuted: includeMuted)
    }
    func orderedAudio(_ links: [MapLink], includeMuted: Bool) -> [MapLink] {
        let attached = includeMuted ? links : links.filter { !style.muted.contains($0.id) }
        if style.audioOrder.isEmpty { return attached }
        let keyed = Dictionary(attached.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let arranged = Set(style.audioOrder)
        return style.audioOrder.compactMap { keyed[$0] } + attached.filter { !arranged.contains($0.id) }
    }

    private var pieces: [Individual] {
        if let individuals { return individuals }
        return targets.enumerated().map { i, key in
            Individual(id: i == 0 ? id : UUID(), idea: key, style: i == 0 ? style : SlideStyle())
        }
    }

    static func combining(_ selection: [Self]) throws -> Self {
        guard selection.count > 1, selection.allSatisfy({ !$0.overview }) else {
            throw PresentationError.invalidSelection
        }
        let keys = selection.flatMap(\.targets)
        guard Set(keys).count == keys.count else { throw PresentationError.invalidSelection }
        var slide = Self(group: keys, style: selection[0].style)
        slide.individuals = selection.flatMap(\.pieces)
        slide.style.notes = selection.map(\.style.notes).filter { !$0.isEmpty }.joined(separator: "\n\n")
        var seen = Set<UUID>()
        slide.style.audioOrder = selection.flatMap(\.style.audioOrder).filter { seen.insert($0).inserted }
        slide.style.muted = Set(selection.flatMap(\.style.muted))
        try slide.style.validate()
        return slide
    }

    var separated: [Self] {
        guard targets.count > 1 else { return [self] }
        let originals = pieces
        let priorNotes = originals.map(\.style.notes).filter { !$0.isEmpty }.joined(separator: "\n\n")
        return originals.enumerated().map { index, entry in
            var result = Self(entry.idea, style: entry.style)
            result.id = entry.id
            if index == 0, let first = individuals?.first {
                if priorNotes != style.notes { result.style.notes = style.notes }
                if first.style.camera != style.camera { result.style.camera = style.camera }
                if first.style.mode != style.mode { result.style.mode = style.mode }
                if first.style.pause != style.pause { result.style.pause = style.pause }
            }
            return result
        }
    }
    public func duplicate() -> Self {
        var result = self
        result.id = UUID()
        result.individuals = individuals?.map { Individual(id: UUID(), idea: $0.idea, style: $0.style) }
        return result
    }
    func excluding(_ ids: Set<IdeaID>) -> Self? {
        guard !overview else { return self }
        var result = self
        result.targets.removeAll(where: ids.contains)
        result.individuals?.removeAll(where: { ids.contains($0.idea) })
        if result.targets.count <= 1 { result.individuals = nil }
        return result.targets.isEmpty ? nil : result
    }
    func validate(seen: inout Set<UUID>, ideas: [IdeaID: Int]) throws {
        guard seen.insert(id).inserted, targets.count <= 200_000,
            targets.allSatisfy({ ideas[$0] != nil }), Set(targets).count == targets.count
        else { throw PresentationError.invalidSlide }
        try style.validate()
        if let individuals {
            guard targets.count > 1, individuals.map(\.idea) == targets else {
                throw PresentationError.invalidSlide
            }
            for part in individuals {
                guard seen.insert(part.id).inserted else { throw PresentationError.invalidSlide }
                try part.style.validate()
            }
        }
    }
}
