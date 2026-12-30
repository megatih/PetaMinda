import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender

enum CanvasTool: String, CaseIterable, Identifiable {
    case select = "Select"
    case marquee = "Select Area"
    case branch = "Draw Branch"
    case box = "Draw Box Branch"
    case freehand = "Trace Branch"
    case relationship = "Draw Relationship"
    case reshape = "Edit Points"

    var id: Self { self }
    var symbol: String {
        switch self {
        case .select: "cursorarrow"
        case .marquee: "rectangle.dashed"
        case .branch: "point.topleft.down.to.point.bottomright.curvepath"
        case .box: "rectangle.and.pencil.and.ellipsis"
        case .freehand: "pencil.tip"
        case .relationship: "arrow.up.right"
        case .reshape: "point.3.connected.trianglepath.dotted"
        }
    }

    var hint: String {
        switch self {
        case .select: ""
        case .marquee: "Drag to select ideas"
        case .branch, .box: "Drag out from an idea"
        case .freehand: "Draw a curve from an idea"
        case .relationship: "Drag between two ideas"
        case .reshape: "Drag a point to reshape"
        }
    }
}

enum HandleEdit: Equatable {
    case tip(IdeaID)
    case guide(IdeaID, Int)
    case caption(IdeaID)
    case size(IdeaID)
    case link(String)
}

struct CanvasHandle {
    var position: CGPoint
    var edit: HandleEdit
}

extension EditorSession {
    var selectedConnection: Connection? {
        guard case .connection(let key) = annotation else { return nil }
        return displayFile.map.connections.first { $0.id == key }
    }

    var selectedBoundary: Boundary? {
        guard case .boundary(let key) = annotation else { return nil }
        return displayFile.map.boundaries.first { $0.id == key }
    }

    func useTool(_ next: CanvasTool) {
        guard draft == nil else { return }
        canvas?.cancelTracking()
        if next != .reshape { annotation = nil }
        pictureID = nil
        tool = next
        canvas?.focus()
    }

    func inspect(_ object: MapAnnotation) {
        guard draft == nil, let scene, !scene.frame(for: object).isNull else { return }
        pictureID = nil
        annotation = object
        tool = .select
        inspector = true
    }

    func addRelationship() {
        guard selection.count == 2 else { return }
        connect(selection[0], to: selection[1])
    }

    func connect(_ a: IdeaID, to b: IdeaID) {
        guard a != b, draft == nil else { return }
        var id = ""
        guard edit("Add Relationship", { id = try $0.map.connect(a, to: b) }) else { return }
        inspect(.connection(id))
    }

    func addBoundary() {
        guard ready else { return }
        let members = Set(selection)
        var id = ""
        guard edit("Add Boundary", { id = try $0.map.enclose(members) }) else { return }
        inspect(.boundary(id))
    }

    func toggleMember(_ id: IdeaID) {
        guard let group = selectedBoundary else { return }
        var members = Set(group.members)
        if members.contains(id) { members.remove(id) } else { members.insert(id) }
        if members.isEmpty { return }
        edit("Change Boundary Membership") { try $0.map.setMembers(members, of: group.id) }
    }

    func changeConnection(_ title: String, change: (inout Connection) -> Void) {
        guard case .connection(let key) = annotation else { return }
        edit(title) { try $0.map.changeConnection(key, change) }
    }

    func changeBoundary(_ title: String, change: (inout Boundary) -> Void) {
        guard case .boundary(let key) = annotation else { return }
        edit(title) { try $0.map.changeBoundary(key, change) }
    }

    func deleteAnnotation() {
        guard let annotation else { return }
        if edit("Delete Annotation", { try $0.map.removeAnnotation(annotation) }) {
            self.annotation = nil
            canvas?.focus()
        }
    }

    func drawBranch(_ tool: CanvasTool, from id: IdeaID, points: [CGPoint]) {
        guard draft == nil, let start = points.first, let end = points.last,
            start.distance(to: end) * camera.scale >= 12, let parent = document.file.map.idea(id),
            parent.kind != .flow, [.branch, .box, .freehand].contains(tool)
        else { return }
        do {
            var pending = document.file
            let branch = try pending.map.add(to: id, kind: tool == .box ? .box : .branch, at: end)
            if tool == .freehand {
                var trace = points
                trace[0] = parent.position
                try pending.map.setGuides(Trace.guides(in: trace, tolerance: 3 / camera.scale), on: branch)
            }
            annotation = nil
            beginCreation(branch, in: pending, name: tool.rawValue)
        } catch { issue = error.localizedDescription }
    }

    var handles: [CanvasHandle] {
        guard draft == nil, let scene else { return [] }
        if let link = selectedConnection, let line = scene.relationships[link.id], link.paint.route == .curved {
            return [
                CanvasHandle(
                    position: line.curve.at(link.title.isEmpty ? 0.5 : 0.32).position, edit: .link(link.id))
            ]
        }
        guard tool == .reshape || (tool == .select && options.showControls), selection.count == 1,
            let idea = current
        else { return [] }
        var result: [CanvasHandle] = []
        if idea.parent != nil {
            result.append(CanvasHandle(position: idea.position, edit: .tip(idea.id)))
            for (i, p) in scene.layout.handles(for: idea).enumerated() {
                result.append(CanvasHandle(position: p, edit: .guide(idea.id, i)))
            }
        }
        if idea.kind == .branch, let label = scene.labelBounds[idea.id] {
            result.append(CanvasHandle(position: label.center, edit: .caption(idea.id)))
        }
        if idea.kind != .branch {
            let box = BoxGeometry(idea).content
            result.append(CanvasHandle(position: CGPoint(x: box.maxX, y: box.maxY), edit: .size(idea.id)))
        }
        return result
    }

    func proposed(_ handle: HandleEdit, to point: CGPoint) throws -> MapFile {
        guard let scene, point.isMapPoint else { throw MapError.invalidGraph }
        return try document.file.edited { file in
            switch handle {
            case .tip(let key):
                guard let p = file.map.idea(key)?.position else { throw MapError.missingIdea }
                try file.map.adjustTip(key, by: CGSize(width: point.x - p.x, height: point.y - p.y))
            case .guide(let key, let index):
                guard let idea = file.map.idea(key) else { throw MapError.missingIdea }
                var points = scene.layout.handles(for: idea)
                guard points.indices.contains(index) else { throw MapError.invalidGraph }
                points[index] = point
                try file.map.setGuides(points, on: key)
            case .caption(let key):
                guard let start = scene.labelBounds[key]?.center else { throw MapError.missingIdea }
                try file.map.modify(key) { idea in
                    idea.labelOffset = (idea.labelOffset ?? .zero).offset(
                        by: CGSize(width: point.x - start.x, height: point.y - start.y))
                }
            case .size(let key):
                try file.map.modify(key) { item in
                    item.size = CGSize(
                        width: max(32, (point.x - item.position.x) * 2),
                        height: max(24, (point.y - item.position.y) * 2))
                }
            case .link(let key):
                try file.map.changeConnection(key) { item in
                    item.paint.route = .curved
                    item.relative = false
                    item.points = [point]
                }
            }
        }
    }

    func commitHandle(_ operation: HandleEdit, to point: CGPoint, revision: Int) {
        guard revision == document.revision else { return }
        edit("Reshape") { $0 = try proposed(operation, to: point) }
    }

    func resetShape() {
        editSelection("Reset Shape") { idea in
            idea.guides = []
            idea.attributes["relativeControls"] = nil
            idea.labelOffset = nil
        }
    }
}

extension EditorSession {
    func selectBranchWithAnnotations() {
        guard ready, let scene else { return }
        select(.branch)
        let included = Set(selection)
        var marks = Set<MapAnnotation>()
        for link in scene.map.connections where scene.relationships[link.id] != nil {
            if included.contains(link.from) || included.contains(link.to) {
                marks.insert(.connection(link.id))
            }
        }
        for group in scene.map.boundaries where scene.boundaryPaths[group.id] != nil {
            if !included.isDisjoint(with: group.members) { marks.insert(.boundary(group.id)) }
        }
        relatedMarks = marks
        if !marks.isEmpty { inspector = true }
    }

    func setRelatedInk(_ ink: String) {
        guard ready, !relatedMarks.isEmpty else { return }
        let marks = relatedMarks
        edit("Match Branch Color") { file in
            for i in file.map.connections.indices where marks.contains(.connection(file.map.connections[i].id)) {
                file.map.connections[i].ink = ink
            }
            for i in file.map.boundaries.indices where marks.contains(.boundary(file.map.boundaries[i].id)) {
                file.map.boundaries[i].ink = ink
            }
        }
    }
}
