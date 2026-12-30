import CoreText
import Foundation
import MindaCore

public enum ScheduleMode: Sendable { case time, gantt }
public enum BarAction: Sendable { case move, start, finish }

public struct TaskRange: Equatable, Sendable {
    public let start: ScheduleTime
    public let finish: ScheduleTime
    public var duration: Int { finish.seconds - start.seconds }
    init(_ item: PlanItem) { self.init(item.start, item.finish) }
    init(_ a: ScheduleTime, _ b: ScheduleTime) { start = a; finish = b }
    func merging(_ other: Self) -> Self { Self(min(start, other.start), max(finish, other.finish)) }
}

public struct ProjectRow: Identifiable, Sendable {
    public let id: IdeaID
    public let frame: CGRect
    public let depth: Int
    public let range: TaskRange?
    public let hasChildren: Bool
}

public struct Swimlane: Sendable {
    public let id: IdeaID?
    public let frame: CGRect
    public let members: [IdeaID]
    public var heading: CGRect { CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: 31) }
}

public struct ScheduleBar: Identifiable, Sendable {
    public let id: IdeaID
    public let item: PlanItem
    public var kind: PlanKind { item.kind }
    public let frame: CGRect
    public let label: CGRect
    public var pickFrame: CGRect { frame.union(label) }
    public func action(at point: CGPoint) -> BarAction {
        guard kind == .task, frame.width >= 14, frame.insetBy(dx: -3, dy: -2).contains(point) else { return .move }
        if abs(point.x - frame.minX) <= 5 { return .start }
        if abs(point.x - frame.maxX) <= 5 { return .finish }
        return .move
    }
}

public struct ScheduleArrow: Sendable {
    public let from: IdeaID
    public let to: IdeaID
    public let dependency: TaskDependency?
    public let relationship: String?
    public let points: [CGPoint]
}

public struct ScheduleLayout: Sendable {
    public static let rowHeight: CGFloat = 36
    public let mode: ScheduleMode
    public let index: GraphIndex
    public let axis: ScheduleAxis
    public let conflicts: Set<IdeaID>
    public let bounds: CGRect
    public let bars: [IdeaID: ScheduleBar]
    public let lanes: [Swimlane]
    public let rows: [ProjectRow]
    public let order: [IdeaID]
    public let arrows: [ScheduleArrow]
    private let byHeight: [IdeaID]

    public init(
        _ map: MindMap, mode: ScheduleMode, width: CGFloat, fallback: ScheduleTime = ScheduleTime(seconds: 0),
        only: Set<IdeaID>? = nil
    ) throws {
        let tree = try map.index()
        let network = try ScheduleNetwork(map)
        var spans = [IdeaID: TaskRange]()
        var ancestor = [IdeaID: IdeaID]()
        var jobs = [IdeaID: PlanItem]()
        var groups = [IdeaID]()
        var ungrouped = [IdeaID]()
        var members = [IdeaID: [IdeaID]]()
        var listed = [IdeaID]()
        var times: TaskRange?
        if let only, only.isEmpty || !only.isSubset(of: tree.positions.keys) { throw MapError.missingIdea }
        let visible = only ?? Set(tree.visible)
        for id in tree.traversal {
            guard only?.contains(id) != false, let i = tree.positions[id] else { continue }
            let entry = map.ideas[i]
            let item = entry.task
            if let parent = entry.parent { ancestor[id] = ancestor[parent] }
            if mode == .gantt && item?.managed == false { continue }
            if mode == .time && item?.inTimeMap == false { continue }
            if item?.kind == .lane { ancestor[id] = id }
            if let item, item.kind != .lane {
                let range = TaskRange(item)
                spans[id] = range
                times = times?.merging(range) ?? range
            }
            guard visible.contains(id) else { continue }
            if mode == .gantt { listed.append(id) }
            guard let item else { continue }
            if item.kind == .lane { groups.append(id); continue }
            jobs[id] = item
            if let lane = ancestor[id] { members[lane, default: []].append(id) } else { ungrouped.append(id) }
        }
        for id in tree.traversal.reversed() {
            guard let parent = tree.parents[id], let range = spans[id] else { continue }
            spans[parent] = spans[parent]?.merging(range) ?? range
        }
        let axis = try ScheduleAxis(
            start: times?.start ?? fallback, end: times?.finish ?? fallback, width: width,
            options: map.scheduleOptions)
        var build = ScheduleTracks(axis: axis, jobs: jobs)
        if mode == .time { build.measureLabels(map, tree) }
        if mode == .time {
            if !ungrouped.isEmpty { build.lane(nil, members: ungrouped) }
            for key in groups { build.lane(key, members: members[key] ?? []) }
        } else {
            for id in listed {
                build.row(id, depth: tree.depth[id] ?? 0, range: spans[id], hasChildren: tree.children[id] != nil)
            }
        }
        self.mode = mode
        self.index = tree
        self.axis = axis
        conflicts = network.conflicts
        bounds = CGRect(x: 0, y: 0, width: width, height: max(36, build.y))
        bars = build.bars
        lanes = build.lanes
        rows = build.rows
        order = build.order
        let coordinates = build.bars
        byHeight = build.order.sorted { (coordinates[$0]?.frame.midY ?? 0) < (coordinates[$1]?.frame.midY ?? 0) }
        arrows = map.scheduleOptions.connections ? build.route(mode == .time ? map.connections : []) : []
    }

    private func firstCenter(after y: CGFloat) -> Int {
        var lo = 0, hi = byHeight.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if (bars[byHeight[mid]]?.frame.midY ?? 0) < y { lo = mid + 1 } else { hi = mid }
        }
        return lo
    }
    public func bars(intersecting rect: CGRect) -> ArraySlice<IdeaID> {
        guard !rect.isNull else { return byHeight[..<0] }
        let low = firstCenter(after: rect.minY - 20)
        let high = firstCenter(after: rect.maxY + 20)
        return byHeight[low..<high]
    }
    public func hit(_ point: CGPoint) -> IdeaID? {
        let lo = firstCenter(after: point.y - 20)
        for id in byHeight.dropFirst(lo) {
            guard let bar = bars[id] else { continue }
            if bar.frame.midY > point.y + 20 { break }
            if bar.pickFrame.contains(point) { return id }
        }
        return nil
    }

    public func edit(_ id: IdeaID, action: BarAction, by dx: CGFloat, snap: Int = 1) throws -> PlanItem {
        guard var item = bars[id]?.item, action == .move || item.kind == .task else {
            throw ScheduleError.invalidTask
        }
        let delta = try axis.shift(dx, snap: snap)
        switch action {
        case .move: try item.shift(delta)
        case .start:
            let first = try item.start.adding(delta)
            guard first < item.finish else { throw ScheduleError.invalidTime }
            item.start = first
        case .finish:
            let last = try item.finish.adding(delta)
            guard last > item.start else { throw ScheduleError.invalidTime }
            item.finish = last
        }
        return item
    }
}

private struct ScheduleTracks {
    let axis: ScheduleAxis
    let jobs: [IdeaID: PlanItem]
    var bars = [IdeaID: ScheduleBar]()
    var rows = [ProjectRow]()
    var lanes = [Swimlane]()
    var order = [IdeaID]()
    var y: CGFloat = 0
    var width: CGFloat { axis.width }
    var labelWidths = [IdeaID: CGFloat]()
    mutating func measureLabels(_ map: MindMap, _ tree: GraphIndex) {
        guard let font = CTFontCreateUIFontForLanguage(.emphasizedSystem, 11, nil) else { return }
        let attributes = [NSAttributedString.Key(kCTFontAttributeName as String): font]
        var lengths = [String: CGFloat]()
        for id in jobs.keys {
            guard let i = tree.positions[id] else { continue }
            let text = String(map.ideas[i].title.prefix(48))
            if lengths[text] == nil {
                let line = CTLineCreateWithAttributedString(
                    NSAttributedString(string: text, attributes: attributes))
                lengths[text] = ceil(CTLineGetTypographicBounds(line, nil, nil, nil))
            }
            // Reserve a status glyph and a small bearing at either end.
            labelWidths[id] = max(72, min(220, (lengths[text] ?? 96) + 19))
        }
    }

    func bar(_ id: IdeaID, task: PlanItem, center: CGFloat, withTitle: Bool) -> ScheduleBar {
        let first = axis.x(task.start), last = axis.x(task.finish)
        let milestone = task.kind == .milestone
        let frame =
            milestone
            ? CGRect(x: first - 9, y: center - 9, width: 18, height: 18)
            : CGRect(x: first, y: center - 10, width: max(3, last - first), height: 20)
        var label = CGRect.null
        if withTitle {
            let desired = labelWidths[id] ?? 138
            if frame.width >= desired + 12 || frame.width > width * 0.62 {
                label = frame.insetBy(dx: 6, dy: 0)
            } else {
                let left = frame.minX - 20, right = width - frame.maxX - 20
                let before = right < desired && left > right
                let available = max(0, min(desired, before ? left : right))
                if available >= 18 {
                    label = CGRect(
                        x: before ? frame.minX - 14 - available : frame.maxX + 14, y: center - 12,
                        width: available, height: 24)
                }
            }
        }
        return ScheduleBar(id: id, item: task, frame: frame, label: label)
    }

    mutating func row(_ id: IdeaID, depth: Int, range: TaskRange?, hasChildren: Bool) {
        let frame = CGRect(x: 0, y: y, width: width, height: ScheduleLayout.rowHeight)
        rows.append(ProjectRow(id: id, frame: frame, depth: depth, range: range, hasChildren: hasChildren))
        if let item = jobs[id] {
            bars[id] = bar(id, task: item, center: frame.midY, withTitle: false)
            order.append(id)
        }
        y += frame.height
    }

    mutating func lane(_ id: IdeaID?, members: [IdeaID]) {
        let top = y
        y += 34
        let arranged = members.compactMap { key in jobs[key].map { bar(key, task: $0, center: 0, withTitle: true) }
        }
        .sorted { $0.pickFrame.minX < $1.pickFrame.minX }
        var tracks = OpenTracks()
        for entry in arranged {
            let index = tracks.assign(entry.pickFrame)
            let mid = y + 20 + CGFloat(index) * 40
            bars[entry.id] = bar(entry.id, task: entry.item, center: mid, withTitle: true)
            order.append(entry.id)
        }
        y += CGFloat(max(1, tracks.count)) * 40 + 5
        let frame = CGRect(x: 0, y: top, width: width, height: y - top)
        lanes.append(Swimlane(id: id, frame: frame, members: members))
    }

    func route(_ relationships: [Connection]) -> [ScheduleArrow] {
        var edges = [ScheduleArrow]()
        func arrow(_ first: IdeaID, _ second: IdeaID, dependency: TaskDependency?, link: String? = nil) {
            guard let a = bars[first], let b = bars[second] else { return }
            let rightOut = dependency?.kind.fromFinish ?? (a.frame.midX < b.frame.midX)
            let rightIn = dependency?.kind.toFinish ?? !rightOut
            let start = CGPoint(x: rightOut ? a.frame.maxX : a.frame.minX, y: a.frame.midY)
            let end = CGPoint(x: rightIn ? b.frame.maxX : b.frame.minX, y: b.frame.midY)
            let fromX = start.x + (rightOut ? 11 : -11)
            let toX = end.x + (rightIn ? 11 : -11)
            let midY = start.y + (start.y < end.y ? 15 : -15)
            let points = [
                start, CGPoint(x: fromX, y: start.y), CGPoint(x: fromX, y: midY),
                CGPoint(x: toX, y: midY), CGPoint(x: toX, y: end.y), end,
            ]
            edges.append(
                ScheduleArrow(from: first, to: second, dependency: dependency, relationship: link, points: points))
        }
        for id in order {
            for edge in jobs[id]?.predecessors ?? [] { arrow(edge.source, id, dependency: edge) }
        }
        for link in relationships { arrow(link.from, link.to, dependency: nil, link: link.id) }
        return edges
    }
}

/// Earliest finishing track first. Sorting by the leading edge lets a
/// crowded day take O(n log n) even when every task starts together.
private struct OpenTracks {
    private var heap = [(right: CGFloat, index: Int)]()
    var count: Int { heap.count }

    mutating func assign(_ rect: CGRect) -> Int {
        if let head = heap.first, head.right + 10 <= rect.minX {
            heap[0].right = rect.maxX
            var i = 0
            while i * 2 + 1 < heap.count {
                var next = i * 2 + 1
                if next + 1 < heap.count && heap[next + 1].right < heap[next].right { next += 1 }
                if heap[i].right <= heap[next].right { break }
                heap.swapAt(i, next)
                i = next
            }
            return head.index
        }
        let entry = count
        heap.append((rect.maxX, entry))
        var i = entry
        while i > 0 && heap[i].right < heap[(i - 1) / 2].right {
            heap.swapAt(i, (i - 1) / 2)
            i = (i - 1) / 2
        }
        return entry
    }
}
