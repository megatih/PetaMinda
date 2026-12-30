import Foundation
import MindaCore

struct OfficeSheet {
    enum Cell: Equatable {
        case text(String)
        case number(String)
        var value: String {
            switch self {
            case .text(let text), .number(let text): text
            }
        }
    }
    struct Row {
        var values: [Cell]
        var level = 0
        var section = false
        var height: Int {
            if values.isEmpty { return 10 }
            let maximum =
                values.map { cell in
                    cell.value.split(separator: "\n").reduce(0) { $0 + max(1, ($1.count + 31) / 32) }
                }.max() ?? 1
            return min(400, max(26, maximum * 15 + 10))
        }
    }
    var rows = [Row]()
    var widths = [Int]()
    var notices = Set<ExchangeNotice>()
    let options: OfficeOptions

    init(_ file: MapFile, options: OfficeOptions) throws {
        self.options = options
        let report = try OfficeReport(file, options: options, includePictures: false)
        notices = report.notices
        guard report.topics.count <= 20_000 else { throw MapError.limitExceeded }
        var columns = [("Section", 14), ("Idea", 36)]
        if !options.nested { columns.append(contentsOf: [("Parent", 30), ("Depth", 10)]) }
        if options.includeNotes { columns.append(("Notes", 44)) }
        if options.project {
            columns += [
                ("Start", 24), ("Finish", 24), ("Hours", 14), ("Completion %", 18), ("Priority", 12),
                ("Status", 18), ("Assigned to", 25), ("Resources", 30), ("Task summary", 36),
            ]
        }
        if options.finance { columns += [("Resource costs", 32), ("Amount", 18)] }
        widths = columns.map(\.1)
        rows.append(Row(values: columns.map { .text($0.0) }, section: true))
        let labels = Dictionary(uniqueKeysWithValues: report.topics.map { ($0.idea.id, $0.label) })
        var total = Decimal.zero
        var branch = false
        var budget = 24 * 1024 * 1024

        for item in report.topics {
            try Task.checkCancellation()
            if item.level == 1 {
                if options.spaced && branch { rows.append(Row(values: [])) }
                branch = true
            }
            let idea = item.idea
            let task = idea.task
            var cells: [Cell] = [.text(item.number), .text(item.label)]
            if !options.nested {
                cells += [.text(idea.parent.flatMap { labels[$0] } ?? ""), .number(String(item.level))]
            }
            if options.includeNotes { cells.append(.text(item.notes)) }
            if options.project {
                if let task {
                    let hours = Double(task.duration) / 3600
                    cells += [
                        .text(task.start.stamp), .text(task.finish.stamp), .number(String(hours)),
                        .number(String(task.progress)), .number(String(task.priority)), .text(task.status.name),
                        .text(task.assignee), .text(task.resources.map(\.name).joined(separator: ", ")),
                        .text(task.summary),
                    ]
                } else {
                    cells.append(contentsOf: repeatElement(.text(""), count: 9))
                }
            }
            if options.finance {
                let resources = task?.resources.filter { !$0.cost.isEmpty } ?? []
                var subtotal = Decimal.zero
                var numeric = false
                for entry in resources {
                    if let amount = Self.amount(entry.cost) {
                        subtotal += amount
                        numeric = true
                    } else {
                        notices.insert(.calculations)
                    }
                }
                total += subtotal
                let details = resources.map { $0.name + " · " + $0.cost }.joined(separator: "\n")
                cells += [
                    .text(details), numeric ? .number(NSDecimalNumber(decimal: subtotal).stringValue) : .text(""),
                ]
            }
            guard cells.allSatisfy({ $0.value.utf16.count <= 32_767 }) else { throw MapError.limitExceeded }
            budget -= cells.reduce(0) { $0 + $1.value.utf8.count }
            guard budget >= 0 else { throw MapError.limitExceeded }
            if options.nested && item.level > 7 { notices.insert(.levels) }
            rows.append(
                Row(values: cells, level: options.nested ? min(7, item.level) : 0, section: item.level <= 1))
        }
        if options.finance {
            var items = Array(repeating: Cell.text(""), count: columns.count)
            items[1] = .text("Total")
            items[columns.count - 1] = .number(NSDecimalNumber(decimal: total).stringValue)
            rows.append(Row(values: items, section: true))
        }
    }

    /// Avoid guessing currency, grouping or locale. Keep original entries
    /// available even when an amount cannot be included in a total.
    private static func amount(_ value: String) -> Decimal? {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let unsigned = text.hasPrefix("-") ? text.dropFirst() : text[...]
        guard !unsigned.isEmpty, unsigned.utf8.count <= 15 else { return nil }
        let parts = unsigned.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } })
        else { return nil }
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }
}
