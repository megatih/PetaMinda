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
        var automatic = true
    }
    enum Direction { case left, right, up, down }

    let document: MapDocument
    let spaces = WorkspaceSession()
    let presentation = SlideSession()
    let space = SpatialPane()
    private(set) var selection: [IdeaID] = [] { didSet { if selection != oldValue { synchronizePanes() } } }
    private(set) var draft: Draft?
    private(set) var scene: MapScene?
    private(set) var camera = Camera()
    private(set) var viewport = CGSize.zero
    private(set) var fitting = true
    private(set) var drawnRevision = -1
    var columns = NavigationSplitViewVisibility.detailOnly
    var inspector = false
    var search = ""
    let find = FindState()
    var spelling: SpellingReview?
    var revealed = Set<IdeaID>()
    var presentedMap: MindMap { scene?.map ?? displayFile.map }
    var browsingVersions = false
    var sourceURL: URL?
    var exportingMap = false
    var printChoices: PrintRequest?
    var printSetup = false
    var quickPrinting = false
    var changingPassword = false
    var locking = false
    var contentTool: ContentTool? { didSet { if contentTool != .audio { recordRequest = nil } } }
    var recordRequest: IdeaID?
    var pictureID: String?
    var sketch: SketchSession?
    var table: TableSession?
    var plan: PlanDraft?
    var planSettings = false
    var focusID: IdeaID?
    var tool = CanvasTool.select
    var annotation: MapAnnotation?
    var gridVisible = false
    var overview = false { didSet { if fitting { fit() } } }
    var showPins = true
    var showOrder = false
    var showFolds = false
    let dragSessionID = UUID()
    var issue: String?
    var dropTarget = false
    @ObservationIgnored weak var undo: UndoManager?
    @ObservationIgnored weak var canvas: MapCanvas?

    let options: AuthoringOptions
    init(document: MapDocument, options: AuthoringOptions = Preferences.shared.value) {
        self.document = document
        self.options = options
        columns = options.showOutline ? .all : .detailOnly
        inspector = options.showInspector
        overview = options.showOverview
        showFolds = options.showFolds
        showOrder = options.showOrder
        showPins = options.showPins
        gridVisible = options.showGrid
        synchronize()
    }

    var displayFile: MapFile { draft?.file ?? document.file }
    var primary: IdeaID? { selection.last }
    var current: Idea? { primary.flatMap { displayFile.map.idea($0) } }
    var hasSelection: Bool { !selection.isEmpty }
    var canDelete: Bool {
        if annotation != nil || pictureID != nil { return draft == nil }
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
        if let pictureID, scene?.pictureBounds[pictureID] == nil { self.pictureID = nil }
        if let annotation, scene?.frame(for: annotation).isNull != false { self.annotation = nil }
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
            if selection.isEmpty { selection = Array(index.visible.prefix(1)) }
        }
    }

    func redraw() {
        do {
            scene = try MapScene(projected(displayFile))
            refreshDiagrams()
        } catch { scene = nil; issue = error.localizedDescription }
        if fitting { fit() }
    }

    func setSelection(_ ids: [IdeaID], reveal: Bool = false) {
        guard draft == nil, let visible = scene?.layout.index.visible else { return }
        annotation = nil
        pictureID = nil
        let allowed = Set(visible)
        var present = Set<IdeaID>()
        selection = ids.filter { allowed.contains($0) && present.insert($0).inserted }
        if reveal { revealSelection() }
    }

    func select(_ id: IdeaID?, extending: Bool = false, reveal: Bool = false) {
        guard draft == nil else { return }
        annotation = nil
        pictureID = nil
        guard let id, scene?.regions[id] != nil else { selection = []; return }
        if extending {
            if selection.contains(id) { selection.removeAll { $0 == id } } else { selection.append(id) }
        } else {
            selection = [id]
        }
        if reveal { revealSelection() }
    }

    func navigate(_ direction: Direction, extending: Bool = false) {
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
            let point = scene.map.ideas[index].position
            let dx = point.x - origin.x, dy = point.y - origin.y
            let along = dx * directionVector.x + dy * directionVector.y
            guard along > 1 else { continue }
            let across = abs(dy * directionVector.x - dx * directionVector.y)
            let cost = hypot(along, across) + across * 1.7
            if cost < best?.distance ?? .infinity { best = (cost, id) }
        }
        if let id = best?.id { select(id, extending: extending, reveal: true) }
    }

    var designSession: DesignSession?

    @discardableResult
    func edit(_ name: String, reflow: Bool = false, _ mutation: (inout MapFile) throws -> Void) -> Bool {
        guard draft == nil else { return false }
        do {
            try document.edit(name, undo: undo) { file in
                try mutation(&file)
                if reflow { try Self.placeIfEnabled(&file) }
            }
            synchronize()
            return true
        } catch {
            issue = error.localizedDescription
            return false
        }
    }

    func editSelection(_ name: String, change: (inout Idea) -> Void) {
        let selected = Set(selection)
        edit(name) { file in
            for i in file.map.ideas.indices where selected.contains(file.map.ideas[i].id) {
                change(&file.map.ideas[i])
            }
        }
    }

    func insert(
        _ placement: Insertion = .child, peer: Bool = false, kind: IdeaKind = .branch, at point: CGPoint? = nil,
        card: BoardCard = .automatic, small: Bool = false
    ) {
        guard draft == nil, let current, current.kind != .flow else { return }
        let operation: Insertion = peer ? .following : placement
        var pending = document.file
        do {
            let id = try pending.map.insert(operation, at: current.id, kind: kind, point: point)
            if card != .automatic || small {
                try pending.map.applyDiagram([id]) {
                    $0.card = card; $0.small = small
                }
            }
            let action =
                switch operation {
                case .above: "Insert Parent"
                case .below: "Insert Intermediate Idea"
                default: kind == .box ? "Add Box" : "Add Branch"
                }
            beginCreation(id, in: pending, name: action, automatic: point == nil)
        } catch { issue = error.localizedDescription }
    }

    func createRoot(_ kind: IdeaKind, at point: CGPoint? = nil) {
        guard draft == nil else { return }
        var pending = document.file
        let origin = point ?? CGPoint(x: scene?.bounds.midX ?? 0, y: (scene?.bounds.maxY ?? 0) + 145)
        do {
            let id = try pending.map.addRoot(kind: kind, at: origin)
            beginCreation(id, in: pending, name: kind == .central ? "Add Central Idea" : "Add Floating Text")
        } catch { issue = error.localizedDescription }
    }

    func beginCreation(_ id: IdeaID, in pending: MapFile, name: String, automatic: Bool = false) {
        guard draft == nil else { return }
        annotation = nil
        pictureID = nil
        if find.visible { closeFind() }
        if let focusID, let focused = try? pending.focused(on: focusID),
            (try? focused.map.index().visible.contains(id)) != true
        {
            showMap()
        }
        draft = Draft(
            id: id, name: name, revision: document.revision, before: selection,
            file: pending, initialText: "", replacesText: true, automatic: automatic)
        selection = [id]
        redraw()
        revealSelection()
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
                    idea.labelRuns = nil
                }
            }
            if active.automatic && value != document.file { try Self.placeIfEnabled(&value) }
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
        if let pictureID { edit("Delete Picture") { try $0.map.deletePicture(pictureID) }; return }
        if annotation != nil { deleteAnnotation(); return }
        let ids = Set(selection)
        let parent = current?.parent
        edit("Delete Ideas", reflow: true) { try $0.map.remove(ids) }
        if let parent, document.file.map.idea(parent) != nil { select(parent) }
    }

    func move(by delta: CGSize) {
        guard delta != .zero, hasSelection else { return }
        let ids = Set(selection)
        edit("Move Ideas") { try $0.map.translate(ids, by: delta) }
    }

    func fold() {
        guard canFold, let current else { return }
        edit(current.collapsed ? "Expand Branch" : "Collapse Branch", reflow: true) { file in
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

    var overviewFrame: CGRect {
        guard overview, viewport.width >= 340, viewport.height >= 260 else { return .null }
        return CGRect(x: viewport.width - 212, y: viewport.height - 194, width: 196, height: 134)
    }

    func fit() {
        fitting = true
        guard let scene, viewport != .zero else { return }
        let regular = Camera.fitted(to: scene.bounds, size: viewport, padding: 62, maximumScale: 1.25)
        guard regular.view(scene.bounds).intersects(overviewFrame) else { camera = regular; return }
        // Choose the larger of the two unobstructed canvas areas.
        let left = Camera.fitted(
            to: scene.bounds, size: CGSize(width: overviewFrame.minX, height: viewport.height), padding: 42,
            maximumScale: 1.25)
        let above = Camera.fitted(
            to: scene.bounds, size: CGSize(width: viewport.width, height: max(1, overviewFrame.minY)), padding: 30,
            maximumScale: 1.25)
        camera = left.scale >= above.scale ? left : above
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
        if let primary { space.reveal(primary) }
        if let primary { for pane in spaces.planning { pane.reveal(primary) } }
        if let primary { for pane in spaces.visible { pane.reveal(primary) } }
        guard let primary, let rect = scene?.regions[primary], viewport != .zero else { return }
        let visible = CGRect(origin: .zero, size: viewport).insetBy(dx: 38, dy: 52)
        let bounds = camera.view(rect)
        guard options.centerSelection || !visible.contains(bounds) || bounds.intersects(overviewFrame) else {
            return
        }
        pan(CGSize(width: visible.midX - bounds.midX, height: visible.midY - bounds.midY))
    }

    func toggleOutline() {
        columns = outlineVisible ? .detailOnly : .all
    }
}
