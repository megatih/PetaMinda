import MindaCore
import Foundation

enum IMXPlan {
    static func read(_ properties: [XMLTree]) throws -> PlanItem? {
        guard let field = properties.first(where: { $0["key"] == "com.thinkbuzan.gaia.cell.task" }),
            let task = field.children.first(where: {
                $0.name == "com.thinkbuzan.gaia.entities.Task" || $0.name == "Task"
            })
        else { return nil }
        guard let start = task.child("StartDate").flatMap({ ScheduleTime(stamp: $0.text) }),
            let finish = task.child("DueDate").flatMap({ ScheduleTime(stamp: $0.text) })
        else { throw ScheduleError.invalidTime }
        var record = PlanItem(start: start, finish: finish)
        guard let priority = Int(task.child("Priority")?.text ?? "0"),
            let completion = Double(task.child("Completion")?.text ?? "0")
        else { throw ScheduleError.invalidTask }
        record.priority = priority
        record.progress = completion
        if completion == 100 { record.status = .complete }
        guard let kind = PlanKind(rawValue: task["pmKind"] ?? record.kind.rawValue),
            let status = TaskStatus(rawValue: task["pmStatus"] ?? record.status.rawValue),
            let member = Bool(task["pmTimeMap"] ?? String(record.inTimeMap))
        else { throw ScheduleError.invalidTask }
        record.kind = kind
        record.status = status
        record.inTimeMap = member
        record.managed = task.child("IsProjectManaged")?.text.lowercased() != "false"
        record.assignee = task.child("TaskTo")?.text ?? ""
        record.summary = task.child("TaskBody")?.text ?? ""
        record.notes = task.child("TaskNote")?.text ?? ""
        for child in task.children {
            if child.name == "ResourceMap" {
                record.resources.append(
                    ProjectResource(try child.required("ResourceName"), cost: child["ResourceCost"] ?? ""))
            }
            if child.name == "Predecessor" {
                guard let kind = DependencyKind(rawValue: child["PredecessorType"] ?? ""),
                    let lag = Int(child["pmLag"] ?? "0")
                else {
                    throw ScheduleError.invalidDependency
                }
                record.predecessors.append(
                    TaskDependency(source: try child.required("PredecessorStructureId"), kind: kind, lag: lag))
            }
        }
        try record.validate()
        return record
    }

    /// An open branch stores the property on the edge. A box stores it on
    /// its vertex. Translate both sorts of references once all IDs are known.
    static func resolve(in map: inout MindMap, _ metadata: XMLTree) {
        map.scheduleOptions.automatic = metadata["projectAutoSchedule"] == "true"
        var remap = [String: IdeaID]()
        for item in map.ideas {
            if let edge = item.incomingID { remap[edge] = item.id }
        }
        for index in map.ideas.indices where map.ideas[index].task?.predecessors.isEmpty == false {
            guard var value = map.ideas[index].task else { continue }
            for i in value.predecessors.indices {
                if let target = remap[value.predecessors[i].source] { value.predecessors[i].source = target }
            }
            map.ideas[index].task = value
        }
    }
}
