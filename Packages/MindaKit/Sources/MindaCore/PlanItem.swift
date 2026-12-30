import Foundation

public enum PlanKind: String, Codable, CaseIterable, Sendable { case task, milestone, lane }
public enum TaskStatus: String, Codable, CaseIterable, Sendable {
    case none, onTrack, atRisk, blocked, complete
    public var name: String {
        switch self {
        case .none: "No Status"
        case .onTrack: "On Track"
        case .atRisk: "At Risk"
        case .blocked: "Blocked"
        case .complete: "Complete"
        }
    }
}
public enum DependencyKind: String, Codable, CaseIterable, Sendable {
    case finishStart = "END_TO_START", startStart = "START_TO_START", finishFinish = "END_TO_END", startFinish =
        "START_TO_END"
    public var fromFinish: Bool { self == .finishStart || self == .finishFinish }
    public var toFinish: Bool { self == .startFinish || self == .finishFinish }
    public var name: String {
        switch self {
        case .finishStart: "Finish to Start"
        case .finishFinish: "Finish to Finish"
        case .startStart: "Start to Start"
        case .startFinish: "Start to Finish"
        }
    }
}

public struct TaskDependency: Codable, Hashable, Sendable {
    public var source: IdeaID
    public var kind: DependencyKind
    public var lag: Int
    public init(source: IdeaID, kind: DependencyKind = .finishStart, lag: Int = 0) {
        self.source = source
        self.kind = kind
        self.lag = lag
    }
}

public struct ProjectResource: Codable, Equatable, Sendable {
    public var name: String
    public var cost: String
    public init(_ name: String, cost: String = "") { self.name = name; self.cost = cost }
}

public struct PlanItem: Codable, Equatable, Sendable {
    public var start: ScheduleTime
    public var finish: ScheduleTime
    public var kind: PlanKind
    public var status = TaskStatus.none
    public var progress: Double = 0
    public var priority = 0
    public var managed = true
    private var hideFromTime: Bool?
    public var inTimeMap: Bool {
        get { kind == .lane || hideFromTime != true }
        set { hideFromTime = newValue || kind == .lane ? nil : true }
    }
    public var assignee = ""
    public var summary = ""
    public var notes = ""
    public var resources = [ProjectResource]()
    public var predecessors = [TaskDependency]()
    public var duration: Int {
        guard start.valid, finish.valid else { return 0 }
        return finish.seconds - start.seconds
    }

    public init(start: ScheduleTime, finish: ScheduleTime) {
        self.start = start
        self.finish = finish
        self.kind = start == finish ? .milestone : .task
    }

    public func validate() throws {
        guard start.valid, finish.valid, finish >= start else { throw ScheduleError.invalidTime }
        guard (kind == .task) == (finish > start), (0...100).contains(progress),
            status != .complete || progress == 100, (0...10).contains(priority),
            assignee.utf8.count <= 8192, summary.utf8.count <= 262144, notes.utf8.count <= 1_048_576,
            resources.count <= 1024,
            resources.allSatisfy({ !$0.name.isEmpty && $0.name.utf8.count <= 8192 && $0.cost.utf8.count <= 1024 })
        else { throw ScheduleError.invalidTask }
        guard predecessors.count <= 4096, (kind != .lane || predecessors.isEmpty) else {
            throw ScheduleError.invalidDependency
        }
    }
    public mutating func setStatus(_ value: TaskStatus) {
        status = value
        if value == .complete { progress = 100 }
    }
    public mutating func setProgress(_ value: Double) {
        guard value.isFinite else { return }
        progress = min(100, max(0, value))
        if progress == 100 { status = .complete } else if status == .complete { status = .none }
    }
    public mutating func advanceProgress() {
        setProgress(progress >= 100 ? 0 : (floor(progress / 10) + 1) * 10)
    }
    public mutating func shift(_ seconds: Int) throws {
        let first = try start.adding(seconds)
        let last = try finish.adding(seconds)
        start = first
        finish = last
    }
    public mutating func resize(seconds: Int) throws {
        guard seconds >= 0 else { throw ScheduleError.invalidTime }
        finish = try start.adding(seconds)
        kind = seconds == 0 ? .milestone : .task
    }
    public mutating func convert(to value: PlanKind) throws {
        guard kind != value else { return }
        if value == .lane && !predecessors.isEmpty { throw ScheduleError.invalidDependency }
        try resize(seconds: value == .task ? ScheduleTime.day : 0)
        kind = value
    }
}

public enum ScheduleUnit: String, Codable, CaseIterable, Sendable {
    case minute, hour, day, week, month, quarter, year
    public var seconds: Int {
        switch self {
        case .minute: 60
        case .hour: 3600
        case .day: ScheduleTime.day
        case .week: 7 * ScheduleTime.day
        case .month: 30 * ScheduleTime.day
        case .quarter: 91 * ScheduleTime.day
        case .year: 365 * ScheduleTime.day
        }
    }
}

public struct ScheduleOptions: Codable, Equatable, Sendable {
    public var automatic = false
    public var connections = true
    public var hints = true
    public var percentage = false
    public var origin: ScheduleTime?
    public var horizon: ScheduleTime?
    public var valid: Bool {
        if origin?.valid == false || horizon?.valid == false { return false }
        if let origin, let horizon { return origin <= horizon }
        return true
    }
    public var unit: ScheduleUnit?
    public init() {}
}

extension PlanItem {
    public var resourceSummary: String {
        resources.map { $0.cost.isEmpty ? $0.name : "\($0.name) (\($0.cost))" }.joined(separator: ", ")
    }
    public var completion: String {
        (progress / 100).formatted(.percent.precision(.fractionLength(0...1)))
    }
}

extension ScheduleTime {
    public static func durationText(_ seconds: Int) -> String {
        if seconds == 0 { return "0s" }
        var amount = seconds.magnitude
        var parts = [String]()
        for (unit, name) in [(UInt(day), "d"), (3600, "h"), (60, "m"), (1, "s")] {
            if amount >= unit { parts.append("\(amount/unit)\(name)"); amount %= unit }
        }
        return (seconds < 0 ? "−" : "") + parts.joined(separator: " ")
    }
}
