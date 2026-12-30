import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

nonisolated enum Workspace: String, CaseIterable, Identifiable, Sendable {
    case map, brainstorm, web, groups, organization, radial, time, project, presentation, spatial
    var id: Self { self }
    var diagram: DiagramKind? { DiagramKind(rawValue: rawValue) }
    var name: String {
        switch self {
        case .map: String(localized: "Mind Map")
        case .brainstorm: String(localized: "Brainstorm")
        case .web: String(localized: "Bubble Web")
        case .groups: String(localized: "Bubble Groups")
        case .organization: String(localized: "Organisational Chart")
        case .radial: String(localized: "Radial Map")
        case .time: String(localized: "Time Map")
        case .project: String(localized: "Project Management")
        case .presentation: String(localized: "Presentation")
        case .spatial: String(localized: "3D Map")
        }
    }
    var symbol: String {
        switch self {
        case .map: "point.3.connected.trianglepath.dotted"
        case .brainstorm: "square.grid.2x2"
        case .web: "circle.hexagongrid"
        case .groups: "circle.circle"
        case .organization: "building.2"
        case .radial: "chart.pie"
        case .time: "calendar.day.timeline.left"
        case .project: "chart.bar.xaxis"
        case .presentation: "rectangle.on.rectangle"
        case .spatial: "cube"
        }
    }
}
enum SplitDirection { case beside, below }

@Observable final class WorkspaceSession {
    var first = Workspace.map
    var second: Workspace?
    var active = Workspace.map
    var axis = SplitDirection.beside
    private let diagrams = Dictionary(
        uniqueKeysWithValues: DiagramKind.allCases.map { ($0, DiagramPane(kind: $0)) })
    private let schedules: [Workspace: SchedulePane] = [
        .time: SchedulePane(.time), .project: SchedulePane(.gantt),
    ]
    func schedule(_ workspace: Workspace) -> SchedulePane? { schedules[workspace] }
    var planning: [SchedulePane] { displayed.compactMap(schedule) }
    var displayed: [Workspace] { [first] + [second].compactMap { $0 } }
    func pane(_ workspace: Workspace) -> DiagramPane? { workspace.diagram.flatMap { diagrams[$0] } }
    var visible: [DiagramPane] { displayed.compactMap(pane) }
    func discardHiddenScenes() {
        for (mode, pane) in schedules where !displayed.contains(mode) { pane.discard() }
        for (kind, pane) in diagrams where !displayed.contains(where: { $0.diagram == kind }) {
            pane.scene = nil
            pane.connection = nil
        }
    }
}

@Observable final class DiagramPane {
    let kind: DiagramKind
    var workspace: Workspace { Workspace(rawValue: kind.rawValue) ?? .map }
    var scene: DiagramScene?
    var focus: IdeaID?
    var showAncestors = false
    var connection: DiagramConnection?
    var connecting: Bool { connection != nil }
    var error: String?
    private(set) var camera = Camera()
    private(set) var viewport = CGSize.zero
    private(set) var fitting = true
    @ObservationIgnored weak var surface: NSView?

    init(kind: DiagramKind) { self.kind = kind }
    func takeFocus() { if let surface { surface.window?.makeFirstResponder(surface) } }

    func update(_ file: MapFile) {
        do {
            if let focus, try !file.map.index().visible.contains(focus) { self.focus = nil }
            let drawing = try DiagramScene(file, kind: kind, focus: focus, includeAncestors: showAncestors)
            scene = drawing
            if let start = connection?.origin, drawing.layout.nodes[start] == nil { connection = nil }
            error = nil
            if fitting { fit() }
        } catch {
            scene = nil
            connection = nil
            self.error = error.localizedDescription
        }
    }

    func resize(_ value: CGSize) {
        guard value != viewport, value.width > 0, value.height > 0 else { return }
        let previous = viewport
        viewport = value
        if fitting {
            fit()
        } else {
            camera.offset.x += (value.width - previous.width) / 2
            camera.offset.y += (value.height - previous.height) / 2
        }
    }
    func fit() {
        fitting = true
        guard let scene, viewport != .zero else { return }
        let top: CGFloat = focus == nil ? 0 : 39
        let size = CGSize(width: viewport.width, height: max(1, viewport.height - top - 39))
        let inset = min(22, max(8, min(size.width, size.height) * 0.06))
        camera = Camera.fitted(to: scene.bounds, size: size, padding: inset, maximumScale: 1.35)
        camera.offset.y += top
    }
    func zoom(_ factor: CGFloat, around point: CGPoint? = nil) {
        guard factor.isFinite, factor > 0 else { return }
        fitting = false
        camera.zoom(to: camera.scale * factor, around: point ?? center)
    }
    var center: CGPoint { CGPoint(x: viewport.width / 2, y: viewport.height / 2) }
    func pan(_ delta: CGSize) { fitting = false; camera.offset = camera.offset.offset(by: delta) }
    func reveal(_ id: IdeaID, centered: Bool = false) {
        guard viewport != .zero, let node = scene?.layout.nodes[id] else { return }
        let frame = camera.view(node.pickFrame)
        let area = CGRect(origin: .zero, size: viewport).insetBy(dx: 25, dy: 48)
        if fitting && !centered && CGRect(origin: .zero, size: viewport).contains(frame) { return }
        guard centered || !area.contains(frame) else { return }
        pan(CGSize(width: center.x - frame.midX, height: center.y - frame.midY))
    }
}

extension EditorSession {
    var activeDiagram: DiagramPane? { spaces.pane(spaces.active) }
    var activeScale: CGFloat {
        spaceActive
            ? space.scale
            : slidesActive
                ? presentation.scale : activeSchedule?.scale ?? activeDiagram?.camera.scale ?? camera.scale
    }

    func changeWorkspace(_ value: Workspace, replacing old: Workspace? = nil) {
        guard draft == nil else { return }
        let previous = old ?? spaces.active
        guard spaces.displayed.contains(previous) else { return }
        if previous != value {
            if spaces.displayed.contains(value), let second = spaces.second {
                spaces.second = spaces.first
                spaces.first = second
            } else if previous == spaces.first {
                spaces.first = value
            } else {
                spaces.second = value
            }
        }
        resetWorkspace(to: value)
    }

    func splitWorkspace(_ axis: SplitDirection, with companion: Workspace? = nil) {
        guard draft == nil else { return }
        spaces.axis = axis
        if spaces.second == nil || companion != nil {
            if let companion, companion != spaces.first {
                spaces.second = companion
            } else {
                spaces.second = spaces.first == .map ? .web : .map
            }
        }
        resetWorkspace(to: spaces.displayed.contains(spaces.active) ? spaces.active : spaces.first)
    }
    func endSplit(keep: Workspace? = nil) {
        guard draft == nil else { return }
        let survivor = keep ?? spaces.active
        guard spaces.displayed.contains(survivor) else { return }
        spaces.first = survivor
        spaces.second = nil
        resetWorkspace(to: survivor)
    }
    func activate(_ value: Workspace) {
        guard spaces.active != value, spaces.displayed.contains(value), draft == nil else { return }
        spaces.active = value
        if value != .map && tool != .select { tool = .select }
    }
    func focusActive() {
        if spaceActive { space.takeFocus(); return }
        if slidesActive { presentation.takeFocus(); return }
        if let activeSchedule {
            activeSchedule.surface?.takeFocus()
        } else if let activeDiagram {
            activeDiagram.takeFocus()
        } else {
            canvas?.focus()
        }
    }
    func nextWorkspace(reverse: Bool = false) {
        let all = Workspace.allCases
        let index = all.firstIndex(of: spaces.active) ?? 0
        changeWorkspace(all[(index + all.count + (reverse ? -1 : 1)) % all.count])
    }
    private func resetWorkspace(to value: Workspace) {
        spaces.discardHiddenScenes()
        activate(value)
        if value != .map {
            canvas?.cancelTracking()
            annotation = nil
            pictureID = nil
            tool = .select
        }
        refreshDiagrams()
        if let primary { activeDiagram?.reveal(primary) }
        focusActive()
    }
    func refreshDiagrams() {
        if spaces.displayed.contains(.presentation) {
            presentation.load(document.file, revision: document.revision)
        } else if presentation.deck != nil {
            presentation.discard()
        }
        for pane in spaces.planning { pane.update(presentedMap) }
        let spatial = spaces.displayed.contains(.spatial)
        if !spatial, space.scene != nil { space.discard() }
        guard !spaces.visible.isEmpty || !spaces.planning.isEmpty || spatial || presentation.deck != nil else {
            return
        }
        let view = MapFile(map: presentedMap, resources: displayFile.resources)
        if spatial { space.update(view) }
        for pane in spaces.visible { pane.update(view) }
        synchronizePanes()
    }
    func synchronizePanes() {
        guard let primary else { return }
        if !spaceActive { space.reveal(primary) }
        if !slidesActive, spaces.displayed.contains(.presentation) { presentation.reveal(primary) }
        for pane in spaces.planning where pane !== activeSchedule { pane.reveal(primary) }
        for pane in spaces.visible {
            if pane.focus != nil, pane.scene?.layout.nodes[primary] == nil, scene?.regions[primary] != nil {
                pane.focus = nil
                pane.update(MapFile(map: presentedMap, resources: displayFile.resources))
                pane.fit()
            }
            if pane !== activeDiagram { pane.reveal(primary) }
        }
    }

    func zoomActive(_ factor: CGFloat) {
        if spaceActive { space.zoom(factor); return }
        if slidesActive { presentation.zoom(factor); return }
        if let pane = activeSchedule {
            pane.zoom(factor)
        } else if let pane = activeDiagram {
            pane.zoom(factor)
        } else {
            zoom(factor)
        }
    }
    func fitActive() {
        if spaceActive { space.fit(); return }
        if slidesActive { presentation.fit(); return }
        if let pane = activeSchedule { pane.fit() } else if let pane = activeDiagram { pane.fit() } else { fit() }
    }
    func focusDiagram(on id: IdeaID?, in pane: DiagramPane) {
        guard draft == nil, id.map({ scene?.regions[$0] != nil }) != false else { return }
        pane.focus = id
        pane.update(MapFile(map: presentedMap, resources: displayFile.resources))
        pane.fit()
        if let id { select(id, reveal: true) }
    }
    func breadcrumbs(for pane: DiagramPane) -> [IdeaID] {
        guard let id = pane.focus, let index = scene?.layout.index else { return [] }
        var chain = [id]
        while let last = chain.last, let parent = index.parents[last] { chain.append(parent) }
        return Array(chain.reversed())
    }
}
