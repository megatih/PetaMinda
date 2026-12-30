import Foundation
import MindaCore

struct LegacyRow {
    let topic: OutlineTopic
    let key: String
    let parent: String?
    let order: Int?
}

struct LegacyRecords {
    private var rows = [LegacyRow]()
    private var positions = [String: Int]()
    var declaredRoot: String?
    var arrows = [(String?, String?, String)]()

    @discardableResult mutating func append(_ topic: OutlineTopic, parent: String?, order: Int?) throws -> String {
        guard rows.count < 200_000 else { throw MapError.limitExceeded }
        let name = topic.key ?? UUID().uuidString
        guard !name.isEmpty, name.utf8.count <= 1024, positions.updateValue(rows.count, forKey: name) == nil else {
            throw MapError.invalidGraph
        }
        rows.append(LegacyRow(topic: topic, key: name, parent: parent, order: order))
        return name
    }

    /// Legacy schemas mix nested nodes with rows sorted independently
    /// of their parent. Resolve references only after the table is complete.
    func emit(to builder: OutlineAssembly) throws {
        guard !rows.isEmpty, rows.contains(where: { !$0.topic.title.isEmpty || $0.topic.picture != nil }) else {
            throw MapError.invalidFile
        }
        if let declaredRoot, positions[declaredRoot] == nil { throw MapError.invalidGraph }
        var children = [Int: [Int]]()
        var roots = [Int]()
        for (i, row) in rows.enumerated() {
            if let key = row.parent, !key.isEmpty, row.key != declaredRoot {
                if let parent = positions[key] { children[parent, default: []].append(i); continue }
                guard ["-1", "0", "null", "none"].contains(key.lowercased()) else { throw MapError.invalidGraph }
            }
            roots.append(i)
        }
        func sorted(_ ids: [Int]) -> [Int] {
            ids.sorted { (rows[$0].order ?? Int.max) < (rows[$1].order ?? Int.max) }
        }
        if let declaredRoot, let root = positions[declaredRoot], roots.count > 1 {
            guard let offset = roots.firstIndex(of: root) else { throw MapError.invalidGraph }
            roots.remove(at: offset)
            children[root, default: []].append(contentsOf: roots)
            roots = [root]
            builder.warnings.insert(.roots)
        }
        var queue = sorted(roots).reversed().map { (index: $0, parent: Int?.none) }
        var count = 0
        while let next = queue.popLast() {
            count += 1
            let row = rows[next.index]
            let index = try builder.add(row.topic, under: next.parent)
            for child in sorted(children[next.index] ?? []).reversed() {
                queue.append((child, index))
            }
        }
        guard count == rows.count else { throw MapError.invalidGraph }
        for (a, b, label) in arrows { builder.connect(a, b, title: label) }
    }
}

extension OutlineAssembly {
    func legacy(_ archive: OutlineContainer, family: OutlineFormat) throws {
        warnings.formUnion([.experimental, .arranged])
        var table = LegacyRecords()
        if family == .mindMeister {
            try readMeister(archive, table: &table)
        } else {
            let data: Data
            switch family {
            case .legacy:
                data = try archive.document(
                    "data.xml", "mindmap.xml", "map.xml", "document.xml", "map.imm", "data.imm")
            case .iThoughts: data = try archive.document("mapdata.xml", "map.xml", "map.itm")
            case .mindGenius: data = try archive.document("map.xml", "mindmap.xml", "document.xml", "map.mgmx")
            case .conceptDraw:
                data = try archive.document("document.xml", "content.xml", "map.xml", "document.cdmm")
            default:
                data = try archive.document("map.xml", "content.xml", "document.xml", "mindmap.xml", "map.dmm")
            }
            let root = try XMLTree.read(data)
            if family == .legacy { vintage = LegacyMap(root: root, archive: archive) }
            try readTopics(root, archive: archive, family: family, table: &table)
        }
        try table.emit(to: self)
    }

    func legacyTask(start: String?, end: String?, progress: String?, priority: String?, unix: Bool = false)
        -> PlanItem?
    {
        guard start != nil || end != nil else { return nil }
        func time(_ value: String?) -> ScheduleTime? {
            guard let value else { return nil }
            if unix, let milliseconds = Int(value), milliseconds != 0 && milliseconds != -1 {
                let seconds = milliseconds / 1000 - (milliseconds % 1000 < 0 ? 1 : 0)
                let date = ScheduleTime(seconds: seconds)
                return date.valid ? date : nil
            }
            let head = String(value.prefix(19)).replacingOccurrences(of: "T", with: " ")
            return ScheduleTime(stamp: head)
        }
        guard let start = time(start), let end = time(end), start <= end else {
            warnings.insert(.task); return nil
        }
        var plan = PlanItem(start: start, finish: end)
        if let level = priority.flatMap(Int.init), (0...10).contains(level) { plan.priority = level }
        if let completion = progress.flatMap(Double.init), (0...100).contains(completion) {
            plan.progress = completion
            if completion == 100 { plan.status = .complete }
        }
        return plan
    }
}
