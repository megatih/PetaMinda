import Foundation
import Testing
import MindaCore

struct PresentationTests {
    func plan() -> MindMap {
        var map = MindMap(title: "Glass", id: "r")
        for (id, parent) in [("a", "r"), ("b", "a"), ("c", "a"), ("d", "b"), ("e", "r"), ("f", "e")] {
            map.ideas.append(Idea(id: id, parent: parent, title: id.uppercased()))
        }
        return map
    }

    @Test func hierarchyToSlides() throws {
        var map = plan()
        let all = ["r", "a", "b", "d", "c", "e", "f"]
        let tree = try map.index()
        #expect(try tree.slides(.branches).flatMap(\.targets) == all)
        #expect(try tree.slides(.mainFirst).flatMap(\.targets) == ["r", "a", "e", "b", "d", "c", "f"])
        #expect(try tree.slides(.twoLevels).flatMap(\.targets) == ["r", "a", "b", "c", "e", "f"])
        #expect(try tree.slides(.mainGroups).map(\.targets) == [["r"], ["a", "b", "d", "c"], ["e", "f"]])
        #expect(try tree.slides(.branches, from: ["b", "a"]).flatMap(\.targets) == ["a", "b", "d", "c"])
        #expect(throws: MapError.missingIdea) { try tree.slides(.branches, from: ["x"]) }
        map.ideas[1].collapsed = true
        map.ideas[5].isHidden = true
        let visible = try map.index()
        #expect(try visible.slides(.branches).flatMap(\.targets) == ["r", "a"])
        #expect(
            try visible.slides(.branches, includingFolded: true).flatMap(\.targets) == ["r", "a", "b", "d", "c"])
        let proposed = try map.suggestedDeck()
        #expect(map.presentations.decks.isEmpty && proposed.slides.count == 3 && proposed.slides[0].overview)
        #expect(proposed.name == "Glass")
    }

    @Test func fillWithoutLosingAuthorOrder() throws {
        var map = plan()
        var a = MapSlide("a")
        a.style.notes = "Hold on this detail"
        let c = MapSlide(group: ["c", "e"])
        let repeatA = MapSlide("a")
        let original = [MapSlide(nil), c, a, repeatA]
        var deck = SlideDeck(name: "Instructions", slides: original)
        let suggested = try map.index().slides(.branches)
        deck.fillGaps(with: suggested)
        let allIDs = Set(original.map(\.id))
        #expect(deck.slides.filter { allIDs.contains($0.id) } == original)
        #expect(deck.slides.map(\.targets) == [[], ["c", "e"], ["f"], ["r"], ["a"], ["b"], ["d"], ["a"]])
        let inserted = deck
        deck.fillGaps(with: suggested)
        #expect(deck == inserted)
        var empty = SlideDeck(name: "Empty")
        empty.fillGaps(with: [])
        #expect(empty.slides.isEmpty)
        map.ideas[1].collapsed = true
        map.ideas[5].isHidden = true
        let visible = try map.index()
        empty.fillGaps(with: try visible.slides(.branches, from: ["a"], includingFolded: true))
        #expect(empty.slides.flatMap(\.targets) == ["a", "b", "d", "c"])
        empty.fillGaps(with: try visible.slides(.mainGroups, includingFolded: true))
        #expect(empty.slides.flatMap(\.targets) == ["r", "a", "b", "d", "c"])
    }

    @Test func applyOrderKeepsCues() throws {
        let map = plan()
        var a = MapSlide("a")
        a.style.notes = "Hello"
        let repeatA = MapSlide("a")
        let first = MapSlide(nil), last = MapSlide(nil), extra = MapSlide("d")
        let pair = MapSlide(group: ["e", "f"])
        let b = MapSlide("b")
        var deck = SlideDeck(name: "Glass", slides: [extra, first, pair, a, last, b, repeatA])
        let tree = try map.index()
        try deck.arrange(like: tree.slides(.twoLevels))
        #expect(deck.slides == [first, last, a, repeatA, b, pair, extra])
        try deck.arrange(like: tree.slides(.mainGroups), combine: true)
        #expect(deck.slides.map(\.targets) == [[], [], ["a"], ["a", "b", "d"], ["e", "f"]])
        #expect(deck.slides[2] == a && deck.slides[4] == pair)
        let sorted = deck
        try deck.arrange(like: tree.slides(.mainGroups), combine: true)
        #expect(deck == sorted)
        try deck.ungroup([3])
        #expect(deck.slides == [first, last, a, repeatA, b, extra, pair])
        let cue = MapSlide(group: ["c", "f"])
        var mixed = SlideDeck(name: "Groups", slides: [cue, a])
        try mixed.arrange(like: tree.slides(.mainGroups), combine: true)
        #expect(mixed.slides == [a, cue])
    }

    @Test func libraryTransactions() throws {
        var map = plan()
        let first = try map.storeDeck(map.suggestedDeck())
        let second = try map.duplicateDeck(first, name: "Lesson")
        #expect(map.presentations.preferred == first && second != first)
        let copy = try #require(map.deck(second))
        #expect(copy.slides.first?.id != map.deck(first)?.slides.first?.id)
        #expect(copy.slides.flatMap(\.targets) == map.deck(first)?.slides.flatMap(\.targets))
        try map.setPreferredDeck(second)
        try map.editDeck(second) {
            $0.name = "Studio"; $0.settings.apply(.lesson)
        }
        let saved = map
        #expect(throws: PresentationError.invalidName) { try map.editDeck(first) { $0.name = "   " } }
        #expect(throws: PresentationError.unknownDeck) { try map.removeDeck(UUID()) }
        #expect(throws: PresentationError.invalidSlide) {
            try map.editDeck(second) { $0.slides.append(MapSlide("missing")) }
        }
        #expect(throws: PresentationError.invalidTiming) { try map.editDeck(second) { $0.settings.pause = .nan } }
        #expect(throws: PresentationError.invalidFraming) {
            try map.editDeck(second) { $0.slides[0].style.camera.zoom = -1 }
        }
        #expect(map == saved)
        try map.removeDeck(second)
        #expect(map.presentations.preferred == first)
        try map.removeDeck(first)
        #expect(map.presentations == PresentationLibrary())
        for preset in DeckPreset.allCases {
            var preferences = DeckSettings()
            preferences.apply(preset)
            #expect(preferences.preset == preset)
            try preferences.validate()
        }
    }

    @Test func editingAndGrouping() throws {
        let map = plan()
        var deck = try map.suggestedDeck()
        deck.slides[2].style.notes = "East wing"
        deck.slides[3].style.pause = 3
        let initial = deck.slides
        let group = try deck.group([2, 3])
        #expect(deck.slides[2].id == group && deck.slides[2].targets == ["a", "b"])
        #expect(deck.slides[2].style.notes.contains("East wing"))
        try deck.ungroup([2])
        #expect(deck.slides == initial)
        #expect(throws: PresentationError.invalidSelection) { try deck.group([0, 3]) }
        #expect(throws: PresentationError.invalidSelection) { try deck.move([97], to: 0) }
        #expect(throws: PresentationError.invalidSelection) { try deck.remove([99]) }
        #expect(deck.slides == initial)
        try deck.move([1, 3], to: deck.slides.count)
        #expect(deck.slides.suffix(2).flatMap(\.targets) == ["r", "b"])
        try deck.move([6, 7], to: 0)
        #expect(deck.slides.prefix(2).flatMap(\.targets) == ["r", "b"])
        try deck.remove([0])
        try deck.insert([MapSlide("r"), MapSlide(nil)], at: 1)
        #expect(deck.slides[2].overview)
        let keys = deck.slides.map(\.id)
        #expect(throws: PresentationError.invalidSelection) { try deck.insert([deck.slides[0]], at: 1) }
        #expect(deck.slides.map(\.id) == keys)
        let missing = try map.index().slides(.branches)
        try deck.remove([0, 1])
        let kept = deck.slides.map(\.id)
        try deck.complete(with: missing, reorder: false)
        #expect(Array(deck.slides.prefix(kept.count)).map(\.id) == kept)
        #expect(Set(deck.slides.flatMap(\.targets)) == Set(missing.flatMap(\.targets)))
        try deck.complete(with: missing, reorder: true)
        #expect(deck.slides.flatMap(\.targets) == missing.flatMap(\.targets))
        #expect(deck.slides.filter(\.overview).count == 2)
    }

    @Test func cleanupAndNarration() throws {
        var file = MapFile(map: plan())
        let first = try file.attach(Data([1]), name: "Intro.m4a", to: "a", audio: true, seconds: 4)
        let second = try file.attach(Data([2]), name: "Note.wav", to: "b", audio: true, seconds: 7)
        var deck = try file.map.suggestedDeck()
        try deck.group([2, 3])
        let tree = try file.map.index()
        #expect(deck.slides[2].audio(in: file.map, tree: tree).map(\.id) == [first.id, second.id])
        deck.slides[2].style.audioOrder = [second.id, first.id]
        #expect(deck.slides[2].audio(in: file.map, tree: tree).first?.id == second.id)
        deck.slides[2].style.muted.insert(second.id)
        #expect(deck.slides[2].audio(in: file.map, tree: tree).count == 1)
        let id = try file.map.storeDeck(deck)
        file = try file.edited { target in
            try target.setDeckMedia(.logo, data: Data([3]), for: id)
            try target.setDeckMedia(.background, data: Data([4]), for: id)
            try target.setDeckMedia(.soundtrack, data: Data([5]), for: id, name: "Song.wav", seconds: 13)
        }
        #expect(file.referencedKeys.count == 5)
        let fragment = try MapFragment(file, ids: ["b"])
        #expect(fragment.map.presentations.decks.isEmpty && fragment.resources.count == 1)
        let cleared = try file.edited { try $0.map.removeDeck(id) }
        #expect(cleared.resources.count == 2)
        let partial = try file.edited { try $0.map.remove(["b"]) }
        #expect(partial.map.deck(id)!.slides[2].targets == ["a"])
        let removed = try file.edited { try $0.map.remove(["a"]) }
        #expect(removed.map.deck(id)?.slides.flatMap(\.targets) == ["r", "e", "f"])
        let noLogo = try file.edited { try $0.setDeckMedia(.logo, data: nil, for: id) }
        #expect(noLogo.resources.count == 4)
        #expect(throws: MapError.invalidFile) { try file.setDeckMedia(.logo, data: Data(), for: id) }
        #expect(throws: PresentationError.invalidTiming) {
            try file.setDeckMedia(.soundtrack, data: Data([6]), for: id, name: "Bad.wav", seconds: -1)
        }
        #expect(file.resources.count == 5)
    }
}
