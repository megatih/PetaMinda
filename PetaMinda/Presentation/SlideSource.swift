import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

extension MapScene {
    @MainActor func neighbor(of key: IdeaID, direction: EditorSession.Direction) -> IdeaID? {
        guard let original = layout.index.positions[key] else { return nil }
        let origin = map.ideas[original].position
        let vector: CGPoint =
            switch direction {
            case .left: CGPoint(x: -1, y: 0)
            case .right: CGPoint(x: 1, y: 0)
            case .up: CGPoint(x: 0, y: -1)
            case .down: CGPoint(x: 0, y: 1)
            }
        var best: (distance: CGFloat, id: IdeaID)?
        for id in layout.index.visible where id != key {
            guard let index = layout.index.positions[id] else { continue }
            let point = map.ideas[index].position
            let dx = point.x - origin.x, dy = point.y - origin.y
            let along = dx * vector.x + dy * vector.y
            guard along > 1 else { continue }
            let across = abs(dy * vector.x - dx * vector.y)
            let cost = hypot(along, across) + across * 1.7
            if cost < best?.distance ?? .infinity { best = (cost, id) }
        }
        return best?.id
    }
}

/// A temporary source selection does not move the playhead or change the map.
@Observable final class SlideSource: Identifiable {
    let scene: MapScene
    let revision: Int
    let deckID: UUID
    let count: Int
    private(set) var ids: [IdeaID]
    var number: String
    var position: Int {
        get { Int(number) ?? 0 }
        set { number = String(newValue) }
    }
    var group = false
    @ObservationIgnored weak var surface: SlideSourceCanvas?

    init?(_ editor: EditorSession) {
        let show = editor.presentation
        guard editor.draft == nil, let scene = editor.scene, let deck = show.deck,
            show.revision == editor.document.revision
        else { return nil }
        self.scene = scene
        deckID = deck.id
        revision = show.revision
        count = deck.slides.count
        number = String((show.indices.last.map { $0 + 1 } ?? count) + 1)
        ids = editor.selection.filter { scene.regions[$0] != nil }
    }

    func title(_ key: IdeaID) -> String {
        guard let i = scene.layout.index.positions[key] else { return "Missing idea" }
        let name = scene.map.ideas[i].title
        return name.isEmpty ? "Untitled idea" : name
    }

    func choose(_ scope: SelectionScope) {
        ids = scene.layout.index.select(scope, from: ids)
        if ids.count == 1 { surface?.reveal() }
    }
    func pick(_ key: IdeaID, extending: Bool = false) {
        guard scene.regions[key] != nil else { return }
        if extending {
            if let i = ids.firstIndex(of: key) { ids.remove(at: i) } else { ids.append(key) }
        } else {
            ids = [key]
        }
        surface?.reveal()
    }
    func move(_ direction: EditorSession.Direction, extending: Bool) {
        guard let current = ids.last else {
            if let first = scene.layout.index.visible.first { pick(first) }
            return
        }
        guard let next = scene.neighbor(of: current, direction: direction) else { return }
        if extending { ids.removeAll { $0 == next }; ids.append(next) } else { ids = [next] }
        surface?.reveal()
    }

    var canInsert: Bool { !ids.isEmpty && (1...count + 1).contains(position) }
    func current(in editor: EditorSession) -> Bool {
        editor.draft == nil && editor.document.revision == revision && editor.presentation.deck?.id == deckID
            && editor.presentation.revision == revision
    }
    func insert(in editor: EditorSession) -> Bool {
        guard canInsert, current(in: editor) else { return false }
        let addition = group ? [MapSlide(group: ids)] : ids.map { MapSlide($0) }
        guard editor.changeDeck("Add Slides", { try $0.insert(addition, at: position - 1) }) else { return false }
        editor.selectSlides(Set(addition.map(\.id)), primary: position - 2 + addition.count)
        return true
    }
}
