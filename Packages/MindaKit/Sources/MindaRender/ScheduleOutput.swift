import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

extension ScheduleScene {
    public static let pageChartWidth: CGFloat = 394
    private static let compactWidth: CGFloat = 400
    private static let tableWidth: CGFloat = 1270

    public func png(tableOnly: Bool = false) throws -> Data {
        try Task.checkCancellation()
        let table: CGFloat = tableOnly ? Self.tableWidth : layout.mode == .gantt ? Self.compactWidth : 0
        let width = ceil(table + (tableOnly ? 0 : layout.bounds.width))
        let height = ceil(layout.bounds.height + Self.headerHeight)
        guard !tableOnly || layout.mode == .gantt,
            width <= 16384, height <= 16384, width * height <= 48_000_000,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw ScheduleError.range }
        context.translateBy(x: 0, y: height)
        context.scaleBy(x: 1, y: -1)
        try drawSection(context, table: table, chart: !tableOnly, offset: 0, height: height - Self.headerHeight)
        try Task.checkCancellation()
        guard let image = context.makeImage() else { throw MapError.invalidFile }
        return try MapImage.encode(image)
    }

    /// Landscape A4. Repeat the heading and time scale above each block of
    /// whole rows. Keeping text in the PDF lets readers search task names.
    public func report(title: String) throws -> Data {
        try Task.checkCancellation()
        let count = layout.rows.count
        let perPage = 13
        let pages = (count + perPage - 1) / perPage
        guard layout.mode == .gantt, layout.axis.width == Self.pageChartWidth, pages > 0, pages <= 2048 else {
            throw ScheduleError.range
        }
        var page = CGRect(x: 0, y: 0, width: 842, height: 595)
        let data = NSMutableData()
        guard let destination = CGDataConsumer(data: data),
            let context = CGContext(consumer: destination, mediaBox: &page, nil)
        else { throw MapError.invalidFile }
        let painter = SchedulePainter(context)
        for number in 0..<pages {
            try Task.checkCancellation()
            try autoreleasepool {
                context.beginPDFPage(nil)
                defer { context.endPDFPage() }
                context.translateBy(x: 24, y: page.height - 20)
                context.scaleBy(x: 1, y: -1)
                painter.text(title, CGRect(x: 0, y: 0, width: 555, height: 24), size: 17, bold: true)
                let conflicts = layout.conflicts.intersection(rowPositions.keys).count
                let detail = "\(layout.order.count) scheduled   ·   \(conflicts) conflicts"
                painter.text(
                    detail, CGRect(x: 558, y: 0, width: 236, height: 24), size: 11, bold: true, center: true,
                    color: conflicts == 0 ? painter.quiet : painter.danger)
                let from = number * perPage
                let height = CGFloat(min(perPage, count - from)) * ScheduleLayout.rowHeight
                context.saveGState()
                context.translateBy(x: 0, y: 33)
                try drawSection(
                    context, table: Self.compactWidth, chart: true,
                    offset: CGFloat(from) * ScheduleLayout.rowHeight, height: height)
                context.restoreGState()
                painter.fill(CGRect(x: 0, y: 535, width: 794, height: 1), painter.rule)
                painter.text(
                    "Local project clock   ·   24-hour days   ·   Diamond indicates a milestone   ·   ! indicates a conflict",
                    CGRect(x: 0, y: 537, width: 683, height: 19), size: 10, color: painter.quiet)
                painter.text(
                    "\(number+1) / \(pages)", CGRect(x: 694, y: 537, width: 100, height: 19), size: 10, bold: true,
                    center: true)
            }
            guard data.length <= 256 * 1024 * 1024 else { throw ScheduleError.range }
        }
        context.closePDF()
        return data as Data
    }

    private func drawSection(_ cg: CGContext, table: CGFloat, chart: Bool, offset: CGFloat, height: CGFloat) throws
    {
        let painter = SchedulePainter(cg)
        let head = Self.headerHeight
        if table > 0 {
            let compact = table == Self.compactWidth
            let columns: [(String, CGFloat)] =
                compact
                ? [("Work and resources", 196), ("Start and finish", 132), ("Done", 72)]
                : [
                    ("Idea", 260), ("Start", 156), ("Finish", 156), ("Duration", 110), ("Done", 72),
                    ("Status", 106), ("Assigned to", 144), ("Resources and costs", 200), ("Priority", 66),
                ]
            painter.fill(CGRect(x: 0, y: 0, width: table, height: head), painter.heading)
            var x: CGFloat = 0
            for (name, width) in columns {
                painter.text(name, CGRect(x: x + 8, y: 0, width: width - 12, height: head), size: 11, bold: true)
                x += width
            }
            cg.saveGState()
            cg.translateBy(x: 0, y: head - offset)
            let section = CGRect(x: 0, y: offset, width: table, height: height)
            cg.clip(to: section)
            painter.fill(section, painter.paper)
            for row in visibleRows(section) {
                try Task.checkCancellation()
                let y = row.frame.minY
                if rowPositions[row.id]?.isMultiple(of: 2) == false {
                    painter.fill(CGRect(x: 0, y: y, width: table, height: row.frame.height), painter.alternate)
                }
                let task = idea(row.id)?.task
                let duration = task?.kind == .lane ? nil : task
                let start = duration?.start ?? row.range?.start
                let finish = duration?.finish ?? row.range?.finish
                let warning = layout.conflicts.contains(row.id)
                let name = title(row.id)
                let resources = task?.resourceSummary ?? ""
                let person = task?.assignee ?? ""
                let done = duration?.completion ?? ""
                let state = warning ? "Conflict" : task?.status.name ?? ""
                let indent = CGFloat(min(5, row.depth)) * 8
                if compact {
                    let summary = [person, resources, task?.summary == name ? "" : task?.summary ?? ""].filter {
                        !$0.isEmpty
                    }.joined(separator: " · ")
                    let top = CGRect(x: 8 + indent, y: y + 2, width: 180 - indent, height: 17)
                    painter.text(name, top, size: 11, bold: row.hasChildren)
                    painter.text(
                        summary.isEmpty ? task?.kind.rawValue.capitalized ?? "Unscheduled" : summary,
                        top.offsetBy(dx: 0, dy: 15), size: 9, color: painter.quiet)
                    let time = CGRect(x: 202, y: y + 2, width: 123, height: 16)
                    painter.text(start?.stamp ?? "—", time, size: 10)
                    painter.text(
                        start == finish ? (start == nil ? "" : "Milestone") : finish?.stamp ?? "",
                        time.offsetBy(dx: 0, dy: 15), size: 10, color: painter.quiet)
                    let progress = CGRect(x: 334, y: y + 2, width: 62, height: 16)
                    painter.text(done, progress, size: 11, bold: true)
                    painter.text(
                        state, progress.offsetBy(dx: 0, dy: 15), size: 9,
                        color: warning ? painter.danger : painter.quiet)
                } else {
                    let elapsed = duration?.duration ?? row.range?.duration
                    let values = [
                        name, start?.stamp ?? "", finish?.stamp ?? "",
                        elapsed.map(ScheduleTime.durationText) ?? "",
                        done, state, person, resources, task.map { String($0.priority) } ?? "",
                    ]
                    var left: CGFloat = 0
                    for (index, column) in columns.enumerated() {
                        let gap = index == 0 ? indent : 0
                        let box = CGRect(
                            x: left + 8 + gap, y: y, width: column.1 - 12 - gap, height: row.frame.height)
                        painter.text(
                            values[index], box, size: 11, bold: row.hasChildren && index == 0,
                            color: warning && index == 5 ? painter.danger : painter.ink)
                        left += column.1
                    }
                }
            }
            cg.restoreGState()
        }
        guard chart else { return }
        cg.saveGState()
        cg.translateBy(x: table, y: 0)
        cg.clip(to: CGRect(x: 0, y: 0, width: layout.bounds.width, height: head))
        drawHeader(in: cg)
        cg.restoreGState()
        cg.saveGState()
        cg.translateBy(x: table, y: head - offset)
        cg.clip(to: CGRect(x: 0, y: offset, width: layout.bounds.width, height: height))
        drawChart(in: cg)
        cg.restoreGState()
        if table > 0 { painter.fill(CGRect(x: table - 1, y: 0, width: 1, height: height + head), painter.rule) }
    }
}
