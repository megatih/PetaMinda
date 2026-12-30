import Foundation
import MindaCore
import MindaGeometry
import MindaRender

extension EditorSession {
    func addSlides(_ mode: SlideInsertion, at slot: Int? = nil) {
        let anchor = slot ?? presentation.indices.last.map { $0 + 1 } ?? presentation.count
        let map = document.file.map
        do {
            let added: [MapSlide]
            switch mode {
            case .overview: added = [MapSlide(nil)]
            case .ideas: added = selection.map { MapSlide($0) }
            case .subtree: added = try map.index().slides(.branches, from: Set(selection), includingFolded: true)
            case .related:
                var ids = Set<IdeaID>()
                let owners = Set(selection)
                for edge in map.connections {
                    if owners.contains(edge.from) { ids.insert(edge.to) }
                    if owners.contains(edge.to) { ids.insert(edge.from) }
                }
                added = try map.index().visible.filter(ids.contains).map { MapSlide($0) }
            }
            guard !added.isEmpty else { issue = "There are no matching ideas to add."; return }
            if changeDeck("Add Slides", { try $0.insert(added, at: anchor) }) {
                selectSlides(Set(added.map(\.id)), primary: anchor + added.count - 1)
            }
        } catch { issue = error.localizedDescription }
    }
    func completeSlides(reorder: Bool, includingFolded: Bool = false) {
        guard let deck = presentation.deck else { return }
        do {
            let additions = try document.file.map.index().slides(
                deck.settings.order, includingFolded: includingFolded)
            changeDeck(reorder ? "Complete and Order Slides" : "Complete Presentation") {
                try $0.complete(with: additions, reorder: reorder)
            }
        } catch { issue = error.localizedDescription }
    }
    func completeGaps(subtree: Bool = false) {
        guard !subtree || hasSelection else { return }
        let source = document.file.map
        changeDeck(subtree ? "Complete Selected Branches" : "Fill Gaps in Presentation") { deck in
            let sequence = try source.index().slides(
                subtree ? .branches : deck.settings.order,
                from: subtree ? Set(selection) : nil, includingFolded: subtree)
            deck.fillGaps(with: sequence)
        }
    }
    func arrangeSlides(preset: DeckPreset? = nil, combine: Bool = false) {
        let map = document.file.map
        changeDeck(preset == nil ? "Arrange Slides" : "Apply Preset and Arrange") { deck in
            if let preset { deck.settings.apply(preset) }
            let template = try map.index().slides(deck.settings.order, includingFolded: true)
            try deck.arrange(like: template, combine: combine)
        }
    }
    func openSlideSource() {
        activate(.presentation)
        presentation.source = SlideSource(self)
    }

    func groupSlides() {
        let ids = presentation.indices
        if changeDeck("Group Slides", { try $0.group(ids) }), let slot = ids.first { jumpToSlide(slot) }
    }
    func ungroupSlides() {
        let ids = presentation.indices
        if changeDeck("Ungroup Slides", { try $0.ungroup(ids) }), let slot = ids.first { jumpToSlide(slot) }
    }
    func moveSlides(to slot: Int) {
        let ids = presentation.indices
        changeDeck("Move Slides") { try $0.move(ids, to: slot) }
    }
    func duplicateSlides() {
        guard let deck = presentation.deck, let last = presentation.indices.last else { return }
        let chosen = presentation.indices.map { deck.slides[$0].duplicate() }
        if changeDeck("Duplicate Slides", { try $0.insert(chosen, at: last + 1) }) {
            selectSlides(Set(chosen.map(\.id)), primary: last + 1)
        }
    }
    func removeSlides() {
        let ids = presentation.indices
        guard let first = ids.first else { return }
        if changeDeck("Delete Slides", { try $0.remove(ids) }) { jumpToSlide(min(first, presentation.count - 1)) }
    }
}
