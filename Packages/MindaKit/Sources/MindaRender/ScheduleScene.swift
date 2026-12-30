import CoreGraphics
import CoreText
import Foundation
import MindaCore
import MindaGeometry

/// Time Map, the pinned Gantt ruler and the report share a flipped, point-based
/// coordinate system. The ruler is separate so it can remain pinned on scroll.
public struct ScheduleScene: Sendable {
    public static let headerHeight: CGFloat = 28
    public let map: MindMap
    public let layout: ScheduleLayout
    public let rowPositions: [IdeaID: Int]

    public init(
        _ map: MindMap, mode: ScheduleMode, width: CGFloat,
        fallback: ScheduleTime = ScheduleTime(seconds: 0), only: Set<IdeaID>? = nil
    ) throws {
        self.map = map
        layout = try ScheduleLayout(map, mode: mode, width: width, fallback: fallback, only: only)
        rowPositions = Dictionary(
            uniqueKeysWithValues: layout.rows.enumerated().map { ($0.element.id, $0.offset) })
    }

    public func idea(_ id: IdeaID) -> Idea? {
        layout.index.positions[id].map { map.ideas[$0] }
    }
    public func title(_ id: IdeaID) -> String {
        let name = idea(id)?.title ?? ""
        return name.isEmpty ? "Untitled" : name
    }
    public func description(of id: IdeaID) -> String {
        var fields = [title(id)]
        if let task = idea(id)?.task {
            fields += [task.kind.rawValue.capitalized]
            if task.kind != .lane {
                fields += [task.start.stamp]
                if task.duration > 0 { fields += [task.finish.stamp, ScheduleTime.durationText(task.duration)] }
                fields += [task.completion, task.status.name]
            }
            fields += [task.assignee, task.resourceSummary, task.summary]
            if layout.conflicts.contains(id) { fields.append("Dependency conflict") }
        } else {
            fields.append("Unscheduled")
        }
        return fields.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    public func drawHeader(
        in context: CGContext, height: CGFloat = headerHeight, dark: Bool = false, contrast: Bool = false
    ) {
        let painter = SchedulePainter(context, dark, contrast)
        let clip = context.boundingBoxOfClipPath
        context.saveGState()
        defer { context.restoreGState() }
        painter.fill(clip, painter.heading)
        let ticks = layout.axis.ticks
        let width = layout.axis.width
        let available = (width - 12) / CGFloat(max(1, ticks.count)) - 4
        let labelWidth: CGFloat = min(98, available)
        var end = -CGFloat.infinity
        for tick in ticks {
            let x = max(4, min(width - labelWidth - 4, tick.x - labelWidth / 2))
            guard x >= end + 3 else { continue }
            end = x + labelWidth
            if x > clip.maxX || end < clip.minX { continue }
            let box = CGRect(x: x, y: 0, width: labelWidth, height: height)
            painter.text(tick.label, box, size: labelWidth < 84 ? 10 : 11, bold: true, center: true)
            painter.fill(CGRect(x: tick.x - 0.5, y: height - 4, width: 1, height: 4), painter.quiet)
        }
        painter.fill(CGRect(x: clip.minX, y: height - 1, width: clip.width, height: 1), painter.rule)
    }

    public func drawChart(
        in context: CGContext, selection: Set<IdeaID> = [], dark: Bool = false, contrast: Bool = false,
        stickyX: CGFloat = 0
    ) {
        let painter = SchedulePainter(context, dark, contrast)
        let clip = context.boundingBoxOfClipPath
        context.saveGState()
        defer { context.restoreGState() }
        painter.fill(clip, painter.paper)
        for row in visibleRows(clip) {
            if selection.contains(row.id) {
                painter.fill(row.frame, painter.chosen)
            } else if rowPositions[row.id]?.isMultiple(of: 2) == false {
                painter.fill(row.frame, painter.alternate)
            }
            if let span = row.range, layout.bars[row.id] == nil {
                let x = layout.axis.x(span.start)
                let last = max(x + 5, layout.axis.x(span.finish))
                let y = row.frame.midY - 3
                painter.fill(CGRect(x: x, y: y, width: last - x, height: 3), painter.quiet)
                for position in [x, last - 2] {
                    painter.fill(CGRect(x: position, y: y, width: 2, height: 8), painter.quiet)
                }
            }
        }
        for tick in layout.axis.ticks where tick.x >= clip.minX - 1 && tick.x < clip.maxX + 1 {
            painter.fill(CGRect(x: tick.x.rounded(), y: clip.minY, width: 1, height: clip.height), painter.rule)
        }
        for lane in layout.lanes where clip.intersects(lane.frame) {
            let selected = lane.id.map { selection.contains($0) } ?? false
            painter.fill(lane.heading, selected ? painter.chosen : painter.heading)
            let name = lane.id.map(title) ?? "Tasks"
            let box = lane.heading.insetBy(dx: 12, dy: 0).offsetBy(dx: stickyX, dy: 0)
            painter.text("\(name)   ·   \(lane.members.count)", box, bold: true)
        }
        for arrow in layout.arrows {
            let warning = arrow.dependency != nil && layout.conflicts.contains(arrow.to)
            painter.arrow(arrow, clip: clip, warning: warning)
        }
        for id in layout.bars(intersecting: clip) {
            guard let bar = layout.bars[id] else { continue }
            painter.bar(
                bar, title: title(id), selected: selection.contains(id), warning: layout.conflicts.contains(id))
        }
    }

    func visibleRows(_ clip: CGRect) -> ArraySlice<ProjectRow> {
        let rows = layout.rows
        guard clip.minY.isFinite, clip.maxY.isFinite else { return rows[...] }
        let h = ScheduleLayout.rowHeight
        let top = Int(max(0, min(CGFloat(rows.count), floor(clip.minY / h))))
        let end = Int(max(CGFloat(top), min(CGFloat(rows.count), ceil(clip.maxY / h))))
        return rows[top..<end]
    }
}

struct SchedulePainter {
    let cg: CGContext
    let paper, alternate, heading, ink, quiet, rule, chosen, accent, danger: CGColor
    let contrast: Bool
    init(_ cg: CGContext, _ dark: Bool = false, _ contrast: Bool = false) {
        self.cg = cg
        self.contrast = contrast
        paper = .mapColor(dark ? "#1F2024" : "#FFFFFF")
        alternate = .mapColor(dark ? "#27282D" : "#F7F9FA")
        heading = .mapColor(dark ? "#32353A" : "#EDF1F5")
        ink = .mapColor(dark ? "#F8FBFF" : "#182837")
        quiet = contrast ? ink : .mapColor(dark ? "#C1CDDA" : "#455E72")
        rule = contrast ? quiet : .mapColor(dark ? "#40434B" : "#DEE5EB")
        chosen = .mapColor(dark ? "#1C4569" : "#DAECFF")
        accent = .mapColor(dark ? "#7CD7FF" : "#0054BE")
        danger = .mapColor(dark ? "#FF9893" : "#AE1825")
    }

    func fill(_ rect: CGRect, _ color: CGColor) { cg.setFillColor(color); cg.fill(rect) }

    func text(
        _ value: String, _ frame: CGRect, size: CGFloat = 12, bold: Bool = false, center: Bool = false,
        color: CGColor? = nil
    ) {
        guard !value.isEmpty, frame.width > 4, frame.height > 4, cg.boundingBoxOfClipPath.intersects(frame) else {
            return
        }
        let font =
            CTFontCreateUIFontForLanguage(bold ? .emphasizedSystem : .system, size, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color ?? ink,
        ]
        func make(_ string: String) -> CTLine {
            CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attrs))
        }
        let source = String(value.prefix(512)).split(whereSeparator: \.isNewline).joined(separator: " ")
        let original = make(source)
        let line =
            CTLineGetTypographicBounds(original, nil, nil, nil) > frame.width
            ? CTLineCreateTruncatedLine(original, frame.width, .end, make("…")) : original
        guard let line else { return }
        let dx = center ? CTLineGetPenOffsetForFlush(line, 0.5, frame.width) : 0
        cg.saveGState()
        let previous = cg.textMatrix
        cg.clip(to: frame)
        cg.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        cg.textPosition = CGPoint(
            x: frame.minX + dx, y: frame.midY + (CTFontGetAscent(font) - CTFontGetDescent(font)) * 0.5)
        CTLineDraw(line, cg)
        cg.textMatrix = previous
        cg.restoreGState()
    }

    func arrow(_ arrow: ScheduleArrow, clip: CGRect, warning: Bool) {
        guard let a = arrow.points.first, let b = arrow.points.last,
            min(a.y, b.y) - 16 <= clip.maxY, max(a.y, b.y) + 16 >= clip.minY
        else { return }
        cg.saveGState()
        defer { cg.restoreGState() }
        let color = warning ? danger : arrow.relationship == nil ? quiet : accent
        cg.setLineJoin(.round)
        cg.setStrokeColor(color)
        cg.setLineWidth(contrast ? 2 : 1.25)
        if arrow.relationship != nil { cg.setLineDash(phase: 0, lengths: [4, 3]) }
        cg.addLines(between: arrow.points)
        cg.strokePath()
        let dx: CGFloat = (arrow.points.dropLast().last?.x ?? b.x) > b.x ? 6 : -6
        cg.setFillColor(color)
        cg.addLines(between: [b, CGPoint(x: b.x + dx, y: b.y - 3.5), CGPoint(x: b.x + dx, y: b.y + 3.5)])
        cg.fillPath()
    }

    func bar(_ bar: ScheduleBar, title: String, selected: Bool, warning: Bool) {
        let frame = bar.frame
        let item = bar.item
        let color: String =
            switch item.status {
            case .none: "#286BB0"
            case .onTrack: "#007163"
            case .atRisk: "#925300"
            case .blocked: "#AC2847"
            case .complete: "#38654D"
            }
        let shape: CGPath
        if item.kind == .milestone {
            shape = .path(
                [
                    CGPoint(x: frame.midX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.midY),
                    CGPoint(x: frame.midX, y: frame.maxY), CGPoint(x: frame.minX, y: frame.midY),
                ], close: true)
        } else {
            shape = CGPath(roundedRect: frame, cornerWidth: 3, cornerHeight: 3, transform: nil)
        }
        if selected || warning || contrast {
            cg.addPath(shape)
            cg.setStrokeColor(selected ? accent : warning ? danger : ink)
            cg.setLineWidth(selected ? 6 : 3)
            cg.strokePath()
            if selected { cg.addPath(shape); cg.setLineWidth(2); cg.setStrokeColor(paper); cg.strokePath() }
        }
        cg.saveGState()
        cg.addPath(shape)
        cg.clip()
        fill(frame, .mapColor(color))
        let progress = item.progress / 100
        if progress > 0 {
            fill(
                CGRect(x: frame.minX, y: frame.minY, width: frame.width * progress, height: frame.height),
                .mapColor("#0C1923", alpha: 0.24))
            fill(
                CGRect(x: frame.minX, y: frame.maxY - 3, width: frame.width * progress, height: 2),
                .mapColor("#FFFFFF", alpha: 0.86))
        }
        cg.restoreGState()
        let label = bar.label
        let inside = label.isNull || frame.contains(label)
        if !inside { fill(label, paper) }
        let suffix =
            warning
            ? "!"
            : item.status == .complete ? "✓" : item.status == .atRisk ? "△" : item.status == .blocked ? "×" : ""
        var caption = label.isNull ? (frame.width > 50 ? item.completion : "") : title
        if !suffix.isEmpty { caption = suffix + " " + caption }
        let area = label.isNull ? frame.insetBy(dx: 2, dy: 1) : label
        if frame.width >= 14 || !label.isNull {
            text(
                caption, area, size: 11, bold: selected || inside, center: inside,
                color: inside ? .mapColor("#FFFFFF") : (warning ? danger : ink))
        }
        if warning && frame.width < 14 && label.isNull {
            text(
                "!", CGRect(x: frame.maxX + 3, y: frame.minY, width: 12, height: frame.height), bold: true,
                color: danger)
        }
    }
}
