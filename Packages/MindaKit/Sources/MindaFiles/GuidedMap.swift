import Foundation
import MindaCore
import MindaGeometry
import MindaRender

public enum GuideIssue: LocalizedError, Sendable, Equatable {
    case topic, empty, limit, goal, heading
    public var errorDescription: String? {
        switch self {
        case .topic: "Give the map a central idea."
        case .empty: "Add at least one item to create this map."
        case .limit: "Shorten the text or split it into fewer items."
        case .goal: "Give this goal a name before adding a date or a step."
        case .heading: "Give each section with content a heading."
        }
    }
}

public enum GuideKind: String, CaseIterable, Identifiable, Sendable {
    case topic = "Start with a Topic", day = "Plan a Day", goals = "Set Goals", coaching = "Coaching Conversation",
        document = "Plan a Document"
    public var id: String { rawValue }
    public var symbol: String {
        switch self {
        case .topic: "lightbulb"
        case .day: "calendar"
        case .goals: "target"
        case .coaching: "person.2"
        case .document: "doc.text"
        }
    }
    public var explanation: String {
        switch self {
        case .topic: "Choose a central idea, an image and the first branches."
        case .day: "Turn a list into timed activities for morning, afternoon and evening."
        case .goals: "Pair outcomes with a first step and an optional milestone."
        case .coaching: "Record strengths, areas to develop and immediate obstacles."
        case .document: "Outline your introduction, main sections and conclusion."
        }
    }
}

public struct GuidedGoal: Sendable, Equatable {
    public var name = ""
    public var step = ""
    public var deadline: ScheduleTime?
    public init() {}
}

public struct GuidePage: Sendable, Equatable, Identifiable {
    public let id = UUID()
    public var heading: String
    public let question: String
    public var text = ""
    public var goals = [GuidedGoal]()
    init(_ heading: String, _ question: String) {
        self.heading = heading
        self.question = question
    }
}

/// Stores the user's responses while navigating backward and forward.
/// Page text is indented for outlines and one item per line for schedules.
public struct GuidedMap: Sendable, Equatable {
    public let kind: GuideKind
    public var title = ""
    public var art: Data?
    public var day = ScheduleTime.local()
    public var pages: [GuidePage]
    public init(_ kind: GuideKind) {
        self.kind = kind
        switch kind {
        case .topic:
            pages = [GuidePage("First branches", "Which ideas belong around the center?")]
        case .day:
            pages = [
                GuidePage("Morning", "What deserves the first hours of your day?"),
                GuidePage("Afternoon", "What needs attention after lunch?"),
                GuidePage("Evening", "What would make a satisfying end to the day?"),
            ]
        case .goals:
            title = "My goals"
            pages = [
                GuidePage("Career", "What would you like to accomplish at work?"),
                GuidePage("Health", "What routine would help you feel better?"),
                GuidePage("Finances", "What would you like to have set aside or paid for?"),
                GuidePage("Personal growth", "What would you like to learn or practice?"),
                GuidePage("Relationships", "Which connection would you like to strengthen?"),
            ]
            for i in pages.indices { pages[i].goals = [GuidedGoal(), GuidedGoal()] }
        case .coaching:
            pages = [
                GuidePage("Strengths", "Which habits and results are working well?"),
                GuidePage("Development", "What would benefit from practice or support?"),
                GuidePage("Obstacles", "What needs to change soon, and who can help?"),
            ]
        case .document:
            pages = [
                GuidePage("Introduction", "What is the question, and why does it matter?"),
                GuidePage("Section 1", "What should the reader understand first?"),
                GuidePage("Section 2", "Which evidence or examples develop the argument?"),
                GuidePage("Conclusion", "What should the reader remember or do?"),
            ]
        }
    }

    public mutating func addSection() {
        guard kind == .document, (2..<14).contains(pages.count) else { return }
        pages.insert(GuidePage("Section \(pages.count-1)", "What belongs in this section?"), at: pages.count - 1)
    }

    public var topic: String {
        let text = clean(title)
        if text.isEmpty, kind == .day, day.valid {
            let format = Date.FormatStyle(
                date: .long, time: .omitted, locale: Locale(identifier: "en_US"),
                calendar: ScheduleTime.calendar, timeZone: .gmt)
            return day.date.formatted(format)
        }
        return text
    }
    private func clean(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    public func build(preview: Bool = false) throws -> MapFile {
        try Task.checkCancellation()
        guard pages.count <= 14, title.utf8.count <= 512 else { throw GuideIssue.limit }
        guard day.valid else { throw ScheduleError.invalidTime }
        guard !topic.isEmpty || preview else { throw GuideIssue.topic }
        var map = MindMap(title: topic.isEmpty ? "Central Idea" : topic)
        let root = map.ideas[0].id
        let start = ScheduleTime(date: ScheduleTime.calendar.startOfDay(for: day.date))
        for (slot, page) in pages.enumerated() {
            try Task.checkCancellation()
            guard page.text.utf8.count <= 32_768, page.heading.utf8.count <= 512,
                page.goals.count <= 8
            else { throw GuideIssue.limit }
            let goals = page.goals.filter {
                !clean($0.name).isEmpty || !clean($0.step).isEmpty || $0.deadline != nil
            }
            let lines = page.text.split(whereSeparator: \.isNewline).map(String.init).filter { !clean($0).isEmpty }
            guard lines.count <= (kind == .day ? 8 : 32), lines.allSatisfy({ $0.utf8.count <= 512 }) else {
                throw GuideIssue.limit
            }
            guard !lines.isEmpty || !goals.isEmpty else { continue }
            let heading = clean(page.heading)
            guard !heading.isEmpty else { throw GuideIssue.heading }
            let group = try kind == .topic ? root : map.add(to: root, title: heading)
            if kind == .coaching {
                let ink = ["#07836E", "#B86B0D", "#C24454"][slot % 3]
                try map.modify(group) { $0.style.ink = ink }
            }
            for goal in goals {
                let name = clean(goal.name), step = clean(goal.step)
                if name.isEmpty {
                    if preview { continue }
                    throw GuideIssue.goal
                }
                guard name.utf8.count <= 512, step.utf8.count <= 512 else { throw GuideIssue.limit }
                let id = try map.add(to: group, title: name)
                if let deadline = goal.deadline {
                    guard deadline.valid else { throw ScheduleError.invalidTime }
                    try map.modify(id) { $0.task = PlanItem(start: deadline, finish: deadline) }
                }
                if !step.isEmpty { try map.add(to: id, title: step) }
            }
            var indent = [(depth: Int, id: IdeaID)]()
            for (row, line) in lines.enumerated() {
                let nested = kind == .document || kind == .topic
                let depth = nested ? line.prefix(while: \.isWhitespace).reduce(0) { $0 + ($1 == "\t" ? 4 : 1) } : 0
                while let last = indent.last, last.depth >= depth { indent.removeLast() }
                let id = try map.add(to: indent.last?.id ?? group, title: clean(line))
                indent.append((depth, id))
                if kind == .day {
                    guard slot < 3 else { throw GuideIssue.limit }
                    let time = try start.adding([8, 13, 18][slot] * 3600 + row * 1800)
                    var item = PlanItem(start: time, finish: try time.adding(1800))
                    item.priority = row + 1
                    try map.modify(id) { $0.task = item }
                }
            }
        }
        guard preview || kind == .topic || map.ideas.count > 1 else { throw GuideIssue.empty }
        let labels = try MapScene.measuredLabels(map)
        try map.arrange(measuring: labels)
        var file = MapFile(map: map)
        if let art {
            guard let image = MapImage.decode(art) else { throw MapError.invalidFile }
            try file.insertPicture(
                art, size: CGSize(width: image.width, height: image.height),
                placement: .attached(root), preferredWidth: 150)
        }
        try file.validate()
        return file
    }
}
