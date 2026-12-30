import Foundation

/// The planning graph is independent of the mind-map hierarchy. A forest
/// edit cannot accidentally establish a dependency and vice versa.
public struct ScheduleNetwork: Sendable {
    public let order: [IdeaID]
    public let conflicts: Set<IdeaID>
    public let successors: [IdeaID: [IdeaID]]
    let positions: [IdeaID: Int]

    public init(_ map: MindMap) throws {
        var slots = [IdeaID: Int]()
        var ready = [IdeaID]()
        var remaining = [IdeaID: Int]()
        var targets = [IdeaID: [IdeaID]]()
        var count = 0
        for (i, idea) in map.ideas.enumerated() {
            guard let task = idea.task else { continue }
            try task.validate()
            guard slots.updateValue(i, forKey: idea.id) == nil else { throw MapError.invalidGraph }
            if task.predecessors.isEmpty {
                ready.append(idea.id)
            } else {
                remaining[idea.id] = task.predecessors.count
            }
            count += task.predecessors.count
            guard count <= 500_000 else { throw MapError.limitExceeded }
        }
        var violations = Set<IdeaID>()
        if count > 0 {
            for item in map.ideas {
                guard let task = item.task, !task.predecessors.isEmpty else { continue }
                var visited = Set<IdeaID>()
                for link in task.predecessors {
                    guard let i = slots[link.source], let earlier = map.ideas[i].task, earlier.kind != .lane,
                        link.source != item.id, visited.insert(link.source).inserted,
                        (-31_557_600_000...31_557_600_000).contains(link.lag)
                    else { throw ScheduleError.invalidDependency }
                    targets[link.source, default: []].append(item.id)
                    let move = Self.delay(earlier, task, link)
                    if move > 0 { violations.insert(item.id) }
                }
            }
        }
        var cursor = 0
        while cursor < ready.count {
            let source = ready[cursor]
            cursor += 1
            for target in targets[source] ?? [] {
                remaining[target, default: 0] -= 1
                if remaining[target] == 0 { ready.append(target) }
            }
        }
        guard ready.count == slots.count else { throw ScheduleError.cycle }
        positions = slots
        order = ready
        successors = targets
        conflicts = violations
    }

    private static func delay(_ from: PlanItem, _ to: PlanItem, _ link: TaskDependency) -> Int {
        let source = link.kind.fromFinish ? from.finish : from.start
        let target = link.kind.toFinish ? to.finish : to.start
        return source.seconds + link.lag - target.seconds
    }

    func resolve(in map: inout MindMap) throws {
        if conflicts.isEmpty { return }
        for id in order {
            guard let i = positions[id], var item = map.ideas[i].task, !item.predecessors.isEmpty else { continue }
            var required = 0
            for edge in item.predecessors {
                guard let slot = positions[edge.source], let source = map.ideas[slot].task else {
                    throw ScheduleError.invalidDependency
                }
                required = max(required, Self.delay(source, item, edge))
            }
            if required > 0 {
                try item.shift(required)
                map.ideas[i].task = item
            }
        }
    }
}

extension MindMap {
    private mutating func reviseSchedule(_ apply: (inout MindMap) throws -> Void) throws {
        var proposed = self
        try apply(&proposed)
        let graph = try ScheduleNetwork(proposed)
        if proposed.scheduleOptions.automatic { try graph.resolve(in: &proposed) }
        self = proposed
    }

    public mutating func autoSchedule(_ on: Bool) throws {
        try reviseSchedule { $0.scheduleOptions.automatic = on }
    }
    public mutating func schedule(_ plan: PlanItem, on id: IdeaID) throws {
        try reviseSchedule { candidate in
            try candidate.modify(id) { $0.task = plan }
        }
    }
    public mutating func changeTasks(_ ids: Set<IdeaID>, change: (inout PlanItem) throws -> Void) throws {
        guard !ids.isEmpty else { throw MapError.missingIdea }
        try reviseSchedule { candidate in
            var changed = 0
            for i in candidate.ideas.indices where ids.contains(candidate.ideas[i].id) {
                guard var item = candidate.ideas[i].task else { throw ScheduleError.invalidTask }
                try change(&item)
                candidate.ideas[i].task = item
                changed += 1
            }
            guard changed == ids.count else { throw MapError.missingIdea }
        }
    }
    mutating func dropPredecessors(_ deleted: Set<IdeaID>) {
        for i in ideas.indices where ideas[i].task?.predecessors.isEmpty == false {
            ideas[i].task?.predecessors.removeAll { deleted.contains($0.source) }
        }
    }
    public mutating func unschedule(_ ids: Set<IdeaID>) throws {
        guard !ids.isEmpty else { throw MapError.missingIdea }
        try reviseSchedule { candidate in
            var removed = 0
            for i in candidate.ideas.indices where ids.contains(candidate.ideas[i].id) {
                candidate.ideas[i].task = nil
                removed += 1
            }
            guard removed == ids.count else { throw MapError.missingIdea }
            candidate.dropPredecessors(ids)
        }
    }

    public mutating func addDependency(
        from source: IdeaID, to destination: IdeaID, kind: DependencyKind = .finishStart, lag: Int = 0
    ) throws {
        guard idea(destination)?.task != nil else { throw ScheduleError.invalidDependency }
        try changeTasks([destination]) {
            $0.predecessors.append(TaskDependency(source: source, kind: kind, lag: lag))
        }
    }
    public mutating func removeDependency(from source: IdeaID, to destination: IdeaID) throws {
        try changeTasks([destination]) { $0.predecessors.removeAll { $0.source == source } }
    }
}
