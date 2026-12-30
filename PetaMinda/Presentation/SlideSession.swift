import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

enum SlideInsertion { case overview, ideas, subtree, related }
enum SlideSelection { case all, none, inverse, descendants, siblings }

@Observable final class SlideSession {
    private(set) var scene: SlideScene?
    private(set) var deck: SlideDeck?
    private(set) var suggested = true
    private(set) var index = 0
    private(set) var selected = Set<UUID>()
    private(set) var revision = -1
    private(set) var error: String?
    private(set) var scale: CGFloat = 1
    var source: SlideSource?
    var showNavigator = true
    var showNotes = false
    var stage: StageWindows?
    var displayID: UInt32?
    var dialog: SlideDialog?
    var exporting = false
    var inspectingDeck = false
    var audio: [MapLink] {
        guard let scene, let current else { return [] }
        return current.audio(in: scene.file.map, tree: scene.drawing.layout.index, includeMuted: true)
    }
    @ObservationIgnored weak var surface: NSView?
    @ObservationIgnored private var preferred: UUID?

    var current: MapSlide? {
        guard let slides = deck?.slides, slides.indices.contains(index) else { return nil }
        return slides[index]
    }
    var count: Int { deck?.slides.count ?? 0 }
    var indices: IndexSet {
        guard let slides = deck?.slides else { return [] }
        return IndexSet(slides.indices.filter { selected.contains(slides[$0].id) })
    }
    var canGroup: Bool {
        guard selected.count > 1, let deck else { return false }
        let targets = indices.flatMap { deck.slides[$0].targets }
        return Set(targets).count == targets.count && indices.allSatisfy { !deck.slides[$0].overview }
    }
    var canSeparate: Bool {
        guard let deck else { return false }
        return indices.contains { deck.slides[$0].targets.count > 1 }
    }
    func title(at slot: Int) -> String { scene?.title(at: slot) ?? "" }
    func takeFocus() { if let surface { surface.window?.makeFirstResponder(surface) } }
    func zoom(_ factor: CGFloat) { if factor > 0 && factor.isFinite { scale = max(0.1, min(8, scale * factor)) } }
    func fit() { scale = 1 }
    func discard() {
        source = nil
        scene = nil
        deck = nil
        revision = -1
        surface = nil
        stage?.end()
    }

    func load(_ file: MapFile, revision: Int, choose: UUID? = nil) {
        guard revision != self.revision || choose != nil else { return }
        stage?.end()
        let prior = index
        let active = current?.id
        if let choose { preferred = choose; selected = []; index = 0 }
        let stored = file.map.deck(preferred) ?? file.map.deck()
        suggested = stored == nil
        preferred = stored?.id
        self.revision = revision
        error = nil
        scene = nil
        do {
            var value = try stored ?? file.map.suggestedDeck()
            if value.settings.automaticOnOpen, choose != nil || deck == nil || value.id != deck?.id {
                try value.complete(with: file.map.index().slides(value.settings.order), reorder: false)
            }
            deck = value
            let surviving = selected.intersection(value.slides.map(\.id))
            if value.slides.isEmpty { selected = []; index = 0; return }
            if !surviving.isEmpty {
                let anchor = value.slides.firstIndex { $0.id == active }
                setSelection(surviving, primary: anchor ?? prior)
            } else {
                index = choose == nil ? min(prior, value.slides.count - 1) : 0
                selected = [value.slides[index].id]
            }
            scene = try SlideScene(file, deck: value)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func setSelection(_ ids: Set<UUID>, primary slot: Int? = nil) {
        guard let deck else { return }
        let previous = selected
        selected = ids.intersection(deck.slides.map(\.id))
        if let slot, deck.slides.indices.contains(slot), selected.contains(deck.slides[slot].id) {
            index = slot; return
        }
        let new = selected.subtracting(previous)
        if let target = deck.slides.lastIndex(where: { new.contains($0.id) }) ?? indices.last { index = target }
    }
    func reveal(_ idea: IdeaID) {
        guard current?.targets.contains(idea) != true, let deck,
            let next = deck.slides.firstIndex(where: { $0.targets.contains(idea) })
        else { return }
        index = next
        selected = [deck.slides[next].id]
    }
}

extension EditorSession {
    var slidesActive: Bool { spaces.active == .presentation }
    func chooseDeck(_ key: UUID) {
        guard draft == nil, document.file.map.deck(key) != nil else { return }
        presentation.load(document.file, revision: document.revision, choose: key)
        presentation.fit()
    }
    func createDeck(_ name: String, preset: DeckPreset, empty: Bool, includingFolded: Bool = false) {
        var key: UUID?
        if edit(
            "New Presentation",
            { file in
                var deck = try file.map.suggestedDeck(preset: preset, includingFolded: includingFolded)
                deck.name = name
                if empty { deck.slides.removeAll() }
                key = try file.map.storeDeck(deck)
            }), let key
        {
            chooseDeck(key)
        }
    }
    func saveSuggestedDeck() {
        guard presentation.suggested, let value = presentation.deck else { return }
        edit("Save Presentation") { try $0.map.storeDeck(value) }
    }
    func duplicateDeck(_ name: String) {
        guard let deck = presentation.deck else { return }
        let value = deck.copied(name: name)
        if edit("Duplicate Presentation", { try $0.map.storeDeck(value) }) { chooseDeck(value.id) }
    }
    func renameDeck(_ name: String) { changeDeck("Rename Presentation") { $0.name = name } }
    func makeDefaultDeck() {
        guard let deck = presentation.deck, !presentation.suggested else { return }
        edit("Set Default Presentation") { try $0.map.setPreferredDeck(deck.id) }
    }
    func deleteDeck() {
        guard let deck = presentation.deck, !presentation.suggested else { return }
        edit("Delete Presentation") { try $0.map.removeDeck(deck.id) }
    }

    @discardableResult
    func changeDeck(_ action: String, _ change: (inout SlideDeck) throws -> Void) -> Bool {
        guard var deck = presentation.deck, presentation.revision == document.revision else { return false }
        return edit(action) { file in
            try change(&deck)
            try file.map.storeDeck(deck)
        }
    }

    func applyDeckSettings(_ name: String, _ change: (inout DeckSettings) -> Void) {
        changeDeck(name) { change(&$0.settings) }
    }
    func editSlides(_ name: String, _ change: (inout MapSlide) -> Void) {
        let ids = presentation.indices
        guard !ids.isEmpty else { return }
        changeDeck(name) { deck in for i in ids { change(&deck.slides[i]) } }
    }

    func selectSlides(_ ids: Set<UUID>, primary: Int? = nil) {
        guard draft == nil else { return }
        activate(.presentation)
        presentation.setSelection(ids, primary: primary)
        guard let current = presentation.current, !current.overview, !ids.isEmpty else { return }
        let visible = Set(scene?.layout.index.visible ?? [])
        let targets = current.targets.filter(visible.contains)
        if !targets.isEmpty { setSelection(targets, reveal: true) }
    }
    func jumpToSlide(_ index: Int, extending: Bool = false) {
        guard let slides = presentation.deck?.slides, slides.indices.contains(index) else { return }
        let picked = extending ? presentation.selected : Set<UUID>()
        selectSlides(picked.union([slides[index].id]), primary: index)
    }
    func selectRelatedSlides(_ mode: SlideSelection) {
        guard let deck = presentation.deck, let tree = presentation.scene?.drawing.layout.index else { return }
        let all = Set(deck.slides.map(\.id))
        let next: Set<UUID>
        switch mode {
        case .all: next = all
        case .none: next = []
        case .inverse: next = all.subtracting(presentation.selected)
        case .descendants, .siblings:
            let targets = presentation.indices.flatMap { deck.slides[$0].targets }
            let keys = Set(tree.select(mode == .descendants ? .descendants : .siblings, from: targets))
            next = Set(deck.slides.filter { !keys.isDisjoint(with: $0.targets) }.map(\.id))
        }
        selectSlides(next)
    }
}
