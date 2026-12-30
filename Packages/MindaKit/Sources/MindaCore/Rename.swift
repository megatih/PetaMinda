import Foundation

extension Idea {
    /// Normalize neighboring spans so repeated edits cannot build up thousands
    /// of redundant fragments. A uniformly styled title uses its normal style.
    public mutating func setTitleRuns(_ values: [LabelRun]) {
        var merged = [LabelRun]()
        for run in values where !run.text.isEmpty {
            if merged.last?.sameAttributes(as: run) == true {
                merged[merged.count - 1].text += run.text
            } else {
                merged.append(run)
            }
        }
        title = merged.map(\.text).joined()
        richTitle = nil
        if let first = merged.first { first.apply(to: &style) }
        labelRuns = merged.count > 1 ? merged : nil
    }

    /// Quick edits are one replacement between the unchanged start and end.
    /// Compare whole graphemes before converting to the UTF-16 ranges used by
    /// the attributed title. Preserve the neighboring style at an insertion.
    public mutating func renamePreservingStyle(_ value: String) {
        guard title != value else { return }
        guard let runs = styledTitle, !value.isEmpty else {
            title = value
            labelRuns = nil
            richTitle = nil
            return
        }
        var a = title.startIndex, b = title.endIndex
        var x = value.startIndex, y = value.endIndex
        while a < b, x < y, title[a] == value[x] {
            title.formIndex(after: &a)
            value.formIndex(after: &x)
        }
        while a < b, x < y, title[title.index(before: b)] == value[value.index(before: y)] {
            title.formIndex(before: &b)
            value.formIndex(before: &y)
        }
        let change = NSRange(a..<b, in: title)
        let inherit = change.length == 0 ? max(0, change.location - 1) : change.location
        var result = [LabelRun]()
        var cursor = 0
        for run in runs {
            let source = run.text as NSString
            let whole = NSRange(location: cursor, length: source.length)
            func include(_ piece: String) {
                guard !piece.isEmpty else { return }
                var next = run
                next.text = piece
                result.append(next)
            }
            if cursor < change.location {
                include(source.substring(to: min(source.length, change.location - cursor)))
            }
            if NSLocationInRange(inherit, whole) { include(String(value[x..<y])) }
            if whole.upperBound > change.upperBound {
                include(source.substring(from: max(0, change.upperBound - cursor)))
            }
            cursor = whole.upperBound
        }
        setTitleRuns(result)
    }
}
