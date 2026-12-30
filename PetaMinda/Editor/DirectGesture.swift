import AppKit
import MindaCore
import MindaGeometry
import MindaRender

struct DirectGesture {
    enum Operation {
        case trace(IdeaID, CanvasTool)
        case handle(HandleEdit)
        case picture(String, PictureAction)
        case marquee([IdeaID])
    }

    let operation: Operation
    let camera: Camera
    let revision: Int
    let start: CGPoint
    var end: CGPoint
    var trace: [CGPoint]
    var preview: MapScene?
    var target: IdeaID?
    var editing: Bool {
        if case .handle = operation { return true }
        if case .picture = operation { return true }
        return false
    }

    init(_ operation: Operation, at origin: CGPoint, editor: EditorSession) {
        self.operation = operation
        camera = editor.camera
        revision = editor.document.revision
        start = origin
        end = origin
        trace = [origin]
    }

    var frame: CGRect {
        CGRect(
            x: min(start.x, end.x), y: min(start.y, end.y), width: abs(end.x - start.x),
            height: abs(end.y - start.y))
    }

    mutating func update(_ location: CGPoint, editor: EditorSession) throws {
        end = camera.world(location)
        if case .handle = operation {
            end = editor.displayFile.map.arrangement.snapped(end)
        } else if case .trace(_, let tool) = operation, tool != .relationship, tool != .freehand {
            end = editor.displayFile.map.arrangement.snapped(end)
        }
        switch operation {
        case .trace(let id, let tool):
            if tool == .relationship {
                let hit = editor.scene?.hit(end, tolerance: 8 / camera.scale)
                target = hit == id ? nil : hit
            }
            if tool == .freehand, let last = trace.last, last.distance(to: end) * camera.scale > 2 {
                if trace.count >= 4096 { trace = stride(from: 0, to: trace.count, by: 2).map { trace[$0] } }
                trace.append(end)
            }
        case .handle(let change):
            guard start.distance(to: end) * camera.scale >= 2 else { preview = nil; return }
            let candidate = try editor.proposed(change, to: end)
            preview = try MapScene(editor.projected(candidate), reusing: preview ?? editor.scene)
        case .picture(let id, let action):
            guard start.distance(to: end) * camera.scale >= 2 else { preview = nil; return }
            let candidate = try editor.adjusted(id, action: action, start: start, end: end)
            preview = try MapScene(editor.projected(candidate), reusing: preview ?? editor.scene)
        case .marquee: break
        }
    }

    func finish(_ editor: EditorSession) {
        guard revision == editor.document.revision else { return }
        switch operation {
        case .trace(let id, .relationship):
            if let target { editor.connect(id, to: target) }
        case .trace(let id, let tool):
            editor.drawBranch(tool, from: id, points: trace + [end])
        case .handle(let change):
            if preview != nil { editor.commitHandle(change, to: end, revision: revision) }
        case .picture(let id, let action):
            guard preview != nil else { editor.selectPicture(id); return }
            let name =
                switch action {
                case .move: "Move Picture"
                case .resize: "Resize Picture"
                case .rotate: "Rotate Picture"
                }
            editor.edit(name) { file in file = try editor.adjusted(id, action: action, start: start, end: end) }
        case .marquee(let previous):
            guard let scene = editor.scene else { return }
            let inside = scene.layout.index.visible.filter { scene.regions[$0]?.intersects(frame) == true }
            editor.setSelection(previous + inside)
        }
    }
}

extension MapCanvas {
    func directGesture(at point: CGPoint, hit id: IdeaID?, extend: Bool) -> DirectGesture? {
        guard editor.draft == nil else { return nil }
        if editor.tool == .select, !extend {
            if let id = editor.pictureID, let area = editor.scene?.pictureBounds[id] {
                let screen = editor.camera.view(area)
                let position = editor.camera.view(point)
                if position.distance(to: CGPoint(x: screen.maxX, y: screen.maxY)) < 11 {
                    return DirectGesture(.picture(id, .resize), at: point, editor: editor)
                }
                let grip = PictureGrip(
                    area: screen, caption: editor.scene?.pictureCaptions[id].map(editor.camera.view))
                if position.distance(to: grip.end) < 11 {
                    return DirectGesture(.picture(id, .rotate), at: point, editor: editor)
                }
            }
            if let picked = editor.scene?.picture(at: point),
                id == nil || editor.displayFile.map.picture(picked)?.layer ?? 0 >= 0
            {
                editor.selectPicture(picked, inspect: false)
                return DirectGesture(.picture(picked, .move), at: point, editor: editor)
            }
        }
        if let handle = editor.handles.first(where: { $0.position.distance(to: point) * editor.camera.scale <= 10 }
        ) {
            return DirectGesture(.handle(handle.edit), at: point, editor: editor)
        }
        switch editor.tool {
        case .marquee:
            return DirectGesture(.marquee(extend ? editor.selection : []), at: point, editor: editor)
        case .branch, .box, .freehand, .relationship:
            guard let id else { return nil }
            editor.select(id)
            return DirectGesture(.trace(id, editor.tool), at: point, editor: editor)
        default:
            if extend, id == nil { return DirectGesture(.marquee(editor.selection), at: point, editor: editor) }
            return nil
        }
    }

    func drawToolOverlay(in cg: CGContext, scene: MapScene, gesture: DirectGesture?) {
        cg.saveGState()
        defer { cg.restoreGState() }
        let color = NSColor.controlAccentColor
        let camera = editor.camera
        func path(_ shape: CGPath, fill: Bool = false) {
            if fill {
                cg.setFillColor(color.withAlphaComponent(0.11).cgColor)
                cg.addPath(shape)
                cg.fillPath()
            }
            cg.setLineWidth(1.75)
            cg.setStrokeColor(color.cgColor)
            cg.addPath(shape)
            cg.strokePath()
        }
        for active in activeMarks {
            cg.saveGState()
            if let label = scene.annotationLabels[active.id] {
                cg.addRect(bounds)
                cg.addRect(camera.view(label).insetBy(dx: -2, dy: -2))
                cg.clip(using: .evenOdd)
            }
            var transform = CGAffineTransform(
                a: camera.scale, b: 0, c: 0, d: camera.scale, tx: camera.offset.x, ty: camera.offset.y)
            cg.setLineDash(phase: 0, lengths: [4, 3])
            switch active {
            case .connection(let key):
                if let route = scene.relationships[key] {
                    let line = CGMutablePath()
                    line.addLines(between: route.curve.points, transform: transform)
                    path(line)
                }
            case .boundary(let key):
                if let shape = scene.boundaryPaths[key]?.copy(using: &transform) { path(shape) }
            }
            cg.restoreGState()
        }
        for handle in editor.handles {
            let point = camera.view(
                gesture?.editing == true && gesture?.start == handle.position
                    ? gesture?.end ?? handle.position : handle.position)
            let r = CGRect(center: point, size: CGSize(width: 11, height: 11))
            let shape: CGPath
            switch handle.edit {
            case .caption, .size:
                shape = CGPath(roundedRect: r, cornerWidth: 2, cornerHeight: 2, transform: nil)
            default:
                shape = CGPath(ellipseIn: r, transform: nil)
            }
            cg.addPath(shape)
            cg.setFillColor(NSColor.white.cgColor)
            cg.fillPath()
            path(shape)
        }
        guard let gesture else { return }
        switch gesture.operation {
        case .marquee:
            path(CGPath(rect: camera.view(gesture.frame), transform: nil), fill: true)
        case .trace(let owner, let tool):
            let p = gesture.start, q = gesture.end
            var anchors = gesture.trace + [q]
            if tool != .freehand && tool != .relationship {
                anchors = BranchLayout.anchors(
                    from: p, to: q, primary: editor.displayFile.map.idea(owner)?.parent == nil, profile: 2)
            }
            let line = CGMutablePath()
            line.addLines(
                between: Curve(points: anchors, smooth: tool != .freehand).points.map { camera.view($0) })
            cg.setLineDash(phase: 0, lengths: [6, 3])
            path(line)
            if let target = gesture.target, let region = scene.regions[target] {
                let box = camera.view(region).insetBy(dx: -6, dy: -6)
                path(CGPath(roundedRect: box, cornerWidth: 8, cornerHeight: 8, transform: nil), fill: true)
            } else if tool == .box {
                let area = CGRect(center: q, size: CGSize(width: 150, height: 54))
                path(
                    CGPath(roundedRect: camera.view(area), cornerWidth: 10, cornerHeight: 10, transform: nil),
                    fill: true)
            }
        case .handle, .picture: break
        }
    }
}
