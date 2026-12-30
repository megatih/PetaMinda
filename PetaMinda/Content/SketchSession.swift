import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

@Observable
final class SketchSession: Identifiable {
    let id = UUID()
    let placement: PicturePlacement
    let revision: Int
    private(set) var history: SketchDraft
    private(set) var tool: SketchTool = .pencil
    private(set) var selection: UUID?
    private(set) var polygon: [CGPoint] = []
    private var stroke: SketchMark?
    private var origin: CGPoint?
    var issue: String?
    var paint = SketchPaint()
    var text = ""

    init(source: Sketch, placement: PicturePlacement, revision: Int) throws {
        history = try SketchDraft(source)
        self.placement = placement
        self.revision = revision
    }

    var preview: Sketch {
        var result = history.current
        if let stroke {
            if let slot = result.marks.firstIndex(where: { $0.id == stroke.id }) {
                result.marks[slot] = stroke
            } else {
                result.marks.append(stroke)
            }
        }
        if !polygon.isEmpty {
            var outline = SketchMark(.pencil, points: polygon, paint: paint)
            outline.paint.width = 2
            result.marks.append(outline)
        }
        return result
    }
    var selected: SketchMark? {
        if let stroke, stroke.id == selection { return stroke }
        return history.current.marks.first { $0.id == selection }
    }

    func choose(_ mode: SketchTool) {
        cancelStroke()
        selection = nil
        tool = mode
    }

    func select(_ id: UUID?) {
        choose(.select)
        selection = id
        if let selected { paint = selected.paint; text = selected.text }
    }

    func cancelStroke() { origin = nil; stroke = nil; polygon = [] }
    func begin(at point: CGPoint) {
        origin = point
        switch tool {
        case .select:
            select(SketchArtist.pick(in: history.current, at: point))
            origin = point
        case .polygon, .image: break
        case .text:
            guard !text.isEmpty else { issue = "Type the text before placing it."; return }
            var label = SketchMark(
                .text, points: [point, point.offset(by: CGSize(width: 225, height: paint.fontSize * 1.5))],
                paint: paint)
            label.text = text
            stroke = label
        case .line, .rectangle, .ellipse: stroke = SketchMark(tool, points: [point, point], paint: paint)
        default: stroke = SketchMark(tool, points: [point], paint: paint)
        }
    }

    func drag(to point: CGPoint) {
        guard let origin else { return }
        switch tool {
        case .select:
            guard var item = history.current.marks.first(where: { $0.id == selection }) else { return }
            item.move(by: CGSize(width: point.x - origin.x, height: point.y - origin.y))
            stroke = item
        case .text where point.distance(to: origin) < 8: break
        case .line, .rectangle, .ellipse, .text: stroke?.points[1] = point
        case .polygon, .image: break
        default:
            if let end = stroke?.points.last, point.distance(to: end) >= 1.5, (stroke?.points.count ?? 0) < 65536 {
                stroke?.points.append(point)
            }
        }
    }

    func end(at point: CGPoint) {
        guard origin != nil else { return }
        drag(to: point)
        origin = nil
        if tool == .polygon {
            if polygon.count >= 3, let start = polygon.first, start.distance(to: point) < 12 {
                closePolygon()
            } else if polygon.count < 65536 {
                polygon.append(point)
            }
            return
        }
        guard let value = stroke else { return }
        stroke = nil
        if value.points.count == 2, value.points[0] == value.points[1], tool != .select { return }
        apply { sketch in
            if let i = sketch.marks.firstIndex(where: { $0.id == value.id }) {
                sketch.marks[i] = value
            } else {
                sketch.marks.append(value)
            }
        }
    }

    func closePolygon() {
        guard polygon.count >= 3 else { return }
        let item = SketchMark(.polygon, points: polygon, paint: paint)
        apply { $0.marks.append(item) }
        polygon.removeAll()
    }

    func place(_ data: Data) throws {
        guard let image = MapImage.decode(data, longestSide: 1600) else { throw LocalIssue.invalidMedia }
        let width = min(CGFloat(image.width), history.current.size.width * 0.55)
        let rect = CGRect(
            center: CGPoint(x: history.current.size.width / 2, y: history.current.size.height / 2),
            size: CGSize(width: width, height: width * CGFloat(image.height) / CGFloat(image.width)))
        var item = SketchMark(.image, points: [rect.origin, CGPoint(x: rect.maxX, y: rect.maxY)])
        item.image = try MapImage.encode(image)
        try history.apply { $0.marks.append(item) }
        select(item.id)
    }

    func applyStyle() {
        guard var value = selected else { return }
        value.paint = paint
        if value.tool == .text { value.text = text }
        apply { sketch in
            if let index = sketch.marks.firstIndex(where: { $0.id == value.id }) { sketch.marks[index] = value }
        }
    }

    func reorder(_ distance: Int) {
        guard let i = history.current.marks.firstIndex(where: { $0.id == selection }),
            history.current.marks.indices.contains(i + distance)
        else { return }
        apply { $0.marks.swapAt(i, i + distance) }
    }
    func resize(_ factor: CGFloat) {
        guard let selected else { return }
        let center = SketchArtist.bounds(selected).center
        apply { sketch in
            guard let index = sketch.marks.firstIndex(where: { $0.id == selected.id }) else { return }
            sketch.marks[index].points = selected.points.map { center.interpolate(to: $0, fraction: factor) }
        }
    }
    func delete() {
        guard let selection else { return }
        apply { $0.marks.removeAll { $0.id == selection } }
        self.selection = nil
    }
    func clear() { cancelStroke(); selection = nil; apply { $0.marks.removeAll() } }
    func paper(_ value: String?) { apply { $0.paper = value } }
    func undo() { cancelStroke(); selection = nil; history.undo() }
    func redo() { cancelStroke(); selection = nil; history.redo() }
    private func apply(_ change: (inout Sketch) -> Void) {
        do { try history.apply(change) } catch { issue = error.localizedDescription }
    }
}

extension EditorSession {
    func startSketch(_ picture: MindaCore.Picture? = nil) {
        guard draft == nil else { return }
        do {
            let content = try picture.map { try Sketch.read(document.file.source(for: $0)) } ?? Sketch()
            let target =
                picture.map { PicturePlacement.replace($0.id) } ?? primary.map(PicturePlacement.attached)
                ?? .floating(defaultImagePoint)
            sketch = try SketchSession(source: content, placement: target, revision: document.revision)
        } catch { issue = error.localizedDescription }
    }
    func commit(_ work: SketchSession) {
        guard sketch === work, work.revision == document.revision else {
            work.issue = LocalIssue.stale.localizedDescription; return
        }
        let value = work.history.current
        var id = ""
        if edit(
            "Edit Sketch",
            { file in
                id = try file.saveDrawing(
                    .sketch, source: value.encoded(),
                    render: SketchArtist.png(
                        value, scale: min(2, 4096 / max(value.size.width, value.size.height))), size: value.size,
                    placement: work.placement)
            })
        {
            sketch = nil
            selectPicture(id)
        } else {
            work.issue = issue; issue = nil
        }
    }
}
