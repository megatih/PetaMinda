import Foundation

public struct PresentationLibrary: Codable, Equatable, Sendable {
    public fileprivate(set) var decks = [SlideDeck]()
    public fileprivate(set) var preferred: UUID?
    public init() {}
    public var resourceKeys: Set<String> { Set(decks.flatMap(\.settings.resourceKeys)) }
    func validate(ideas: [IdeaID: Int]) throws {
        guard decks.count <= 512 else { throw MapError.limitExceeded }
        let ids = Set(decks.map(\.id))
        guard ids.count == decks.count, preferred.map(ids.contains) ?? decks.isEmpty else {
            throw PresentationError.unknownDeck
        }
        var count = 0
        for deck in decks {
            count += deck.slides.reduce(0) { $0 + max(1, $1.targets.count) }
            guard count <= 500_000 else { throw MapError.limitExceeded }
            try deck.validate(ideas: ideas)
        }
    }
}

extension MindMap {
    public func suggestedDeck(preset: DeckPreset = .standard, includingFolded: Bool = false) throws -> SlideDeck {
        var settings = DeckSettings()
        settings.apply(preset)
        if preset == .standard, let preferences = presentationDefaults { settings = preferences }
        let slides = try index().slides(settings.order, includingFolded: includingFolded)
        let label = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return SlideDeck(
            name: label.isEmpty ? "Presentation" : String(label.prefix(200)), settings: settings,
            slides: [MapSlide(nil)] + slides)
    }
    public func deck(_ id: UUID? = nil) -> SlideDeck? {
        guard let key = id ?? presentations.preferred else { return nil }
        return presentations.decks.first { $0.id == key }
    }
    @discardableResult public mutating func storeDeck(_ deck: SlideDeck) throws -> UUID {
        var proposed = presentations
        if let index = proposed.decks.firstIndex(where: { $0.id == deck.id }) {
            proposed.decks[index] = deck
        } else {
            proposed.decks.append(deck)
        }
        if proposed.preferred == nil { proposed.preferred = deck.id }
        try proposed.validate(ideas: index().positions)
        presentations = proposed
        return deck.id
    }
    public mutating func editDeck(_ id: UUID, change: (inout SlideDeck) throws -> Void) throws {
        guard var value = deck(id) else { throw PresentationError.unknownDeck }
        try change(&value)
        guard value.id == id else { throw PresentationError.unknownDeck }
        try storeDeck(value)
    }
    @discardableResult public mutating func duplicateDeck(_ id: UUID, name: String) throws -> UUID {
        guard let value = deck(id) else { throw PresentationError.unknownDeck }
        return try storeDeck(value.copied(name: name))
    }
    public mutating func removeDeck(_ id: UUID) throws {
        guard deck(id) != nil else { throw PresentationError.unknownDeck }
        var proposed = presentations
        proposed.decks.removeAll { $0.id == id }
        if proposed.preferred == id { proposed.preferred = proposed.decks.first?.id }
        presentations = proposed
    }
    public mutating func setPreferredDeck(_ id: UUID) throws {
        guard deck(id) != nil else { throw PresentationError.unknownDeck }
        presentations.preferred = id
    }
    mutating func removeSlideTargets(_ ids: Set<IdeaID>) {
        guard !presentations.decks.isEmpty else { return }
        var library = presentations
        for i in library.decks.indices {
            library.decks[i].slides = library.decks[i].slides.compactMap { $0.excluding(ids) }
        }
        presentations = library
    }
    func validateDecks(_ positions: [IdeaID: Int]) throws {
        try presentationDefaults?.validate()
        if presentationDefaults?.resourceKeys.isEmpty == false { throw MapError.invalidFile }
        if !presentations.decks.isEmpty || presentations.preferred != nil {
            try presentations.validate(ideas: positions)
        }
    }
}

extension MapFile {
    public mutating func setDeckMedia(
        _ type: DeckMedia, data: Data?, for id: UUID, name: String = "Track", seconds: Double = 0
    ) throws {
        if let data {
            guard !data.isEmpty else { throw MapError.invalidFile }
            guard data.count <= Self.attachmentLimit else { throw MapError.limitExceeded }
        }
        let key = data.map(mediaKey)
        try map.editDeck(id) { deck in
            switch type {
            case .logo: deck.settings.logo = key
            case .background: deck.settings.background = key
            case .soundtrack:
                deck.settings.soundtrack = key.map { Soundtrack(key: $0, name: name, seconds: seconds) }
                if key != nil {
                    deck.settings.sound = .soundtrack
                } else if deck.settings.sound == .soundtrack {
                    deck.settings.sound = .silent
                }
            }
        }
        if let data, let key { resources[key] = data }
    }
}
