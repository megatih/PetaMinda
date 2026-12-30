import Foundation
import MindaCore
import MindaRender
import UniformTypeIdentifiers

extension EditorSession {
    func choosePresentationMedia(_ item: DeckMedia) {
        let current = document.revision
        let id = presentation.deck?.id
        Task {
            guard let url = await LocalFiles.choose("Add", types: item == .soundtrack ? [.audio] : [.image]).first
            else { return }
            do {
                let bytes = try await LocalFiles.read(url)
                guard document.revision == current, presentation.deck?.id == id, slidesActive else {
                    throw LocalIssue.stale
                }
                setPresentationMedia(item, data: bytes, name: url.lastPathComponent)
            } catch is CancellationError {} catch { issue = error.localizedDescription }
        }
    }

    func setPresentationMedia(_ item: DeckMedia, data: Data?, name: String = "Track") {
        guard let deck = presentation.deck, presentation.revision == document.revision else { return }
        edit("Change Presentation Media") { file in
            var seconds: Double = 0
            if let data {
                if item == .soundtrack {
                    seconds = try AudioClip(data: data, name: name).duration
                } else if MapImage.decode(data) == nil {
                    throw LocalIssue.invalidMedia
                }
            }
            try file.map.storeDeck(deck)
            try file.setDeckMedia(item, data: data, for: deck.id, name: name, seconds: seconds)
        }
    }
    func moveNarration(_ id: UUID, by delta: Int) {
        var clips = presentation.audio.map(\.id)
        guard presentation.selected.count == 1, let i = clips.firstIndex(of: id),
            (-1...1).contains(delta), clips.indices.contains(i + delta)
        else { return }
        clips.swapAt(i, i + delta)
        editSlides("Reorder Narration") { $0.style.audioOrder = clips }
    }
    func muteNarration(_ id: UUID, muted: Bool) {
        guard presentation.selected.count == 1, presentation.audio.contains(where: { $0.id == id }) else { return }
        editSlides("Change Narration") { slide in
            if muted { slide.style.muted.insert(id) } else { slide.style.muted.remove(id) }
        }
    }

    /// Move a selection to its one-based starting position in the resulting list.
    func moveSlidesToPosition(_ position: Int) {
        let chosen = presentation.indices
        guard position > 0, position <= presentation.count - chosen.count + 1, !chosen.isEmpty else { return }
        var slot = position - 1
        for i in chosen where i <= slot { slot += 1 }
        moveSlides(to: slot)
    }
}
