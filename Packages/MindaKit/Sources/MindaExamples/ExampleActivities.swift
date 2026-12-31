import Foundation
import MindaCore
import MindaRender

extension ExampleTopic {
    /// Use ordinary editable native features. Resolve all endpoints against the
    /// same preorder before arranging the map or creating user-specific IDs.
    func prepare(_ map: inout MindMap) throws {
        guard map.ideas.count == branchCount + 1 else { throw MapError.invalidGraph }
        let ids = map.ideas.map(\.id)
        let tree = try map.index()
        let board = views.contains("Brainstorm")
        map.diagrams.autoExpand = views.contains("Bubble Groups")
        map.diagrams.webCurves = true
        for i in map.ideas.indices.dropFirst() {
            let depth = tree.depth[ids[i]] ?? 1
            if board {
                let children = tree.children[ids[i]] ?? []
                map.ideas[i].diagram.card = depth == 1 ? .group : children.isEmpty ? .idea : .list
            }
            if views.contains("Organisational Chart"), depth == 1 {
                map.ideas[i].diagram.vertical = true
            }
        }
        for (position, job) in work.enumerated() {
            guard let dates = job.interval else { throw MapError.invalidFile }
            var task = PlanItem(start: dates.lowerBound, finish: dates.upperBound)
            task.assignee = job.owner
            task.resources = [ProjectResource(job.resource)]
            task.notes = job.notes
            task.priority = task.kind == .milestone ? 9 : 5
            task.managed = views.contains("Project Management")
            task.predecessors = job.after.map { TaskDependency(source: ids[$0]) }
            if position == 0 {
                task.setStatus(.complete)
            } else if job.after.isEmpty && task.kind == .task {
                task.progress = 25
                task.status = .onTrack
            }
            map.ideas[job.node].task = task
            if views.contains("Organisational Chart") {
                map.ideas[job.node].diagram.subtitle = job.owner
            }
        }
        if !work.isEmpty {
            map.scheduleOptions.automatic = true
            // Reuse the existing heading for each phase. Dates and dependencies
            // belong to the actual jobs, never to their descriptive parents.
            for i in map.ideas.indices where map.ideas[i].parent == ids.first && map.ideas[i].task == nil {
                let members = tree.descendants(of: [ids[i]]).compactMap { tree.positions[$0] }
                let tasks = members.compactMap { map.ideas[$0].task }
                guard tasks.count >= 2, let first = tasks.map(\.start).min() else { continue }
                var lane = PlanItem(start: first, finish: first)
                lane.kind = .lane
                lane.managed = views.contains("Project Management")
                lane.assignee = Array(Set(tasks.map(\.assignee))).sorted().joined(separator: ", ")
                lane.notes = map.ideas[i].content.note?.text ?? map.ideas[i].title
                map.ideas[i].task = lane
            }
            guard try ScheduleNetwork(map).conflicts.isEmpty else { throw MapError.invalidGraph }
        }
        for link in links {
            let target = map.ideas[link.target].title
            let existing = map.ideas[link.source].content.note?.text
            let explanation = "Related idea — " + target + "\n" + link.why
            map.ideas[link.source].content.note = MapNote(
                [existing, explanation].compactMap { $0 }.joined(separator: "\n\n"))
        }
    }

    func connect(_ map: inout MindMap, scene: MapScene) throws {
        let routing = ExampleRoutes(scene: scene)
        let ids = map.ideas.map(\.id)
        for link in links {
            _ = try map.connect(ids[link.source], to: ids[link.target])
            let i = map.connections.count - 1
            let guides = try routing.guides(from: map.ideas[link.source], to: map.ideas[link.target])
            map.connections[i].points = guides
            // Legacy IMX readers terminate links at a box centre. A tip there
            // would sit on its caption. Use a plain association for boxed ideas.
            map.connections[i].arrowhead =
                map.ideas[link.target].kind == .branch
                ? LinkMarker.open.rawValue : LinkMarker.none.rawValue
            map.connections[i].dashed = true
            map.connections[i].layer = -1
            map.connections[i].width = 1.8
            map.connections[i].appearance?.opacity = 0.52
            map.connections[i].appearance?.pattern = .dots
        }
        if views.contains("Brainstorm"), let section = sections.firstIndex(where: { $0.tag != nil }) {
            let node = 1 + sections.prefix(section).reduce(0) { $0 + $1.branchCount }
            try map.enclose([ids[node]])
        }
    }
}
