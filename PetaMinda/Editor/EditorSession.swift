import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

@MainActor
@Observable
final class EditorSession {
    struct Draft: Identifiable {
        let id: IdeaID
        let name: String
        let revision: Int
        let before: [IdeaID]
        let file: MapFile
        let initialText: String
        let replacesText: Bool
    }
    enum Direction { case left, right, up, down }

    let document: MapDocument
    private(set) var selection: [IdeaID] = []
    private(set) var draft: Draft?
    private(set) var scene: MapScene?
    private(set) var camera = Camera()
    private(set) var viewport = CGSize.zero
    private(set) var fitting = true
    private(set) var drawnRevision = -1
    var columns = NavigationSplitViewVisibility.detailOnly
    var inspector = false
    var search = ""
    var issue: String?
    var dropTarget = false
    @ObservationIgnored weak var undo: UndoManager?
    @ObservationIgnored weak var canvas: MapCanvas?

    init(document: MapDocument) {
        self.document = document
        synchronize()
    }

    var displayFile: MapFile { draft?.file ?? document.file }
    var primary: IdeaID? { selection.last }
    var current: Idea? { primary.flatMap { displayFile.map.idea($0) } }
    var hasSelection: Bool { !selection.isEmpty }
    var canDelete: Bool {
        guard let index = scene?.layout.index, hasSelection, draft == nil else { return false }
        return !index.roots.allSatisfy(selection.contains)
    }
    var canFold: Bool {
        guard let primary else { return false }
        return scene?.layout.index.children[primary] != nil && draft == nil
    }
    var outlineVisible: Bool { columns != .detailOnly }

    func synchronize() {
        guard document.revision != drawnRevision else { return }
        let fallback = draft?.before ?? selection
        draft = nil
        let oldIndex = scene?.layout.index
        redraw()
        drawnRevision = document.revision
        guard let index = scene?.layout.index else { selection = []; return }
        let visible = Set(index.visible)
        selection = fallback.filter(visible.contains)
        if selection.isEmpty {
            if let prior = fallback.last, let previous = oldIndex,
                let offset = previous.visible.firstIndex(of: prior)
            {
                selection =
                    previous.visible[..<offset].reversed().first(where: visible.contains).map { [$0] } ?? []
            }
            if selection.isEmpty { selection = Array(index.roots.prefix(1)) }
        }
    }

    private func redraw() {
        do { scene = try MapScene(displayFile) } catch { scene = nil; issue = error.localizedDescription }
        if fitting { fit() }
    }

    func select(_ id: IdeaID?, extending: Bool = false, reveal: Bool = false) {
        guard draft == nil else { return }
        guard let id, scene?.layout.index.positions[id] != nil else { selection = []; return }
        if extending {
            if selection.contains(id) { selection.removeAll { $0 == id } } else { selection.append(id) }
        } else {
            selection = [id]
        }
        if reveal { revealSelection() }
    }

    func navigate(_ direction: Direction) {
        guard let scene, let current else {
            select(scene?.layout.index.roots.first, reveal: true)
            return
        }
        let origin = current.position
        let directionVector: CGPoint =
            switch direction {
            case .left: CGPoint(x: -1, y: 0)
            case .right: CGPoint(x: 1, y: 0)
            case .up: CGPoint(x: 0, y: -1)
            case .down: CGPoint(x: 0, y: 1)
            }
        var best: (distance: CGFloat, id: IdeaID)?
        for id in scene.layout.index.visible where id != current.id {
            guard let index = scene.layout.index.positions[id] else { continue }
            let point = displayFile.map.ideas[index].position
            let dx = point.x - origin.x, dy = point.y - origin.y
            let along = dx * directionVector.x + dy * directionVector.y
            guard along > 1 else { continue }
            let across = abs(dy * directionVector.x - dx * directionVector.y)
            let cost = hypot(along, across) + across * 1.7
            if cost < best?.distance ?? .infinity { best = (cost, id) }
        }
        if let id = best?.id { select(id, reveal: true) }
    }

    func edit(_ name: String, _ mutation: (inout MapFile) throws -> Void) {
        guard draft == nil else { return }
        do {
            try document.edit(name, undo: undo, mutation)
            synchronize()
        } catch { issue = error.localizedDescription }
    }

    func editSelection(_ name: String, change: (inout Idea) -> Void) {
        let selected = Set(selection)
        edit(name) { file in
            for i in file.map.ideas.indices where selected.contains(file.map.ideas[i].id) {
                change(&file.map.ideas[i])
            }
        }
    }

    func insert(peer: Bool = false, kind: IdeaKind = .branch, at point: CGPoint? = nil) {
        guard draft == nil, let current else { return }
        let target = peer ? current.parent ?? current.id : current.id
        var pending = document.file
        do {
            let id = try pending.map.add(to: target, kind: kind, at: point)
            draft = Draft(
                id: id, name: kind == .box ? "Add Box" : "Add Branch",
                revision: document.revision, before: selection,
                file: pending, initialText: "", replacesText: true)
            selection = [id]
            redraw()
            revealSelection()
        } catch { issue = error.localizedDescription }
    }

    func rename(startingWith replacement: String? = nil) {
        guard draft == nil, let current else { return }
        draft = Draft(
            id: current.id, name: "Edit Idea", revision: document.revision,
            before: selection, file: document.file,
            initialText: replacement ?? current.title, replacesText: replacement != nil)
        revealSelection()
    }

    func commit(_ title: String) {
        guard let active = draft else { return }
        guard active.revision == document.revision else { synchronize(); return }
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty && active.before != selection { cancel(); return }
        var value = active.file
        do {
            try value.map.modify(active.id) { idea in
                if idea.title != cleaned {
                    idea.title = cleaned
                    idea.richTitle = nil
                }
            }
            draft = nil
            try document.edit(active.name, undo: undo) { $0 = value }
            synchronize()
            revealSelection()
        } catch {
            selection = active.before
            draft = nil
            redraw()
            issue = error.localizedDescription
        }
    }

    func cancel() {
        guard let active = draft else { return }
        draft = nil
        selection = active.before
        redraw()
    }

    func delete() {
        guard canDelete else { return }
        let ids = Set(selection)
        let parent = current?.parent
        edit("Delete Ideas") { try $0.map.remove(ids) }
        if let parent, document.file.map.idea(parent) != nil { select(parent) }
    }

    func move(by delta: CGSize) {
        guard delta != .zero, hasSelection else { return }
        let ids = Set(selection)
        edit("Move Ideas") { try $0.map.translate(ids, by: delta) }
    }

    func fold() {
        guard canFold, let current else { return }
        edit(current.collapsed ? "Expand Branch" : "Collapse Branch") { file in
            try file.map.modify(current.id) { $0.collapsed.toggle() }
        }
    }

    func resize(_ size: CGSize) {
        guard size != viewport, size.width > 0, size.height > 0 else { return }
        let prior = viewport
        viewport = size
        if fitting {
            fit()
        } else {
            camera.offset.x += (size.width - prior.width) / 2
            camera.offset.y += (size.height - prior.height) / 2
        }
    }

    func fit() {
        fitting = true
        guard let scene, viewport != .zero else { return }
        camera = .fitted(to: scene.bounds, size: viewport, padding: 62, maximumScale: 1.25)
    }

    func pan(_ delta: CGSize) {
        fitting = false
        camera.offset = camera.offset.offset(by: delta)
    }

    func zoom(_ factor: CGFloat, around point: CGPoint? = nil) {
        guard factor.isFinite, factor > 0 else { return }
        fitting = false
        camera.zoom(
            to: camera.scale * factor, around: point ?? CGPoint(x: viewport.width / 2, y: viewport.height / 2))
    }

    func revealSelection() {
        guard let primary, let rect = scene?.regions[primary], viewport != .zero else { return }
        let visible = CGRect(origin: .zero, size: viewport).insetBy(dx: 38, dy: 52)
        let bounds = camera.view(rect)
        guard !visible.contains(bounds) else { return }
        pan(CGSize(width: visible.midX - bounds.midX, height: visible.midY - bounds.midY))
    }

    func toggleOutline() {
        columns = outlineVisible ? .detailOnly : .all
    }
}
