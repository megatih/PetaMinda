import Foundation

public enum ScheduleError: LocalizedError, Equatable, Sendable {
    case invalidTime, invalidTask, invalidDependency, cycle, range
    public var errorDescription: String? {
        switch self {
        case .invalidTime: "Choose a valid date and a finish at or after the start."
        case .invalidTask: "Check the task type, priority, completion and resources."
        case .invalidDependency: "Link two different scheduled items once. A swimlane can’t be a dependency."
        case .cycle: "That link would create a loop in the schedule."
        case .range: "The chart is too large for this output. Choose fewer tasks or a smaller scale."
        }
    }
}

/// Project clocks are floating local times. A fixed Gregorian calendar
/// represents their components identically even after a time-zone change.
public struct ScheduleTime: Codable, Hashable, Comparable, Sendable {
    public static let minimum = -11_676_096_000  // 1600-01-01
    public static let maximum = 253_402_300_799  // Last second of 9999
    public static let day = 86_400
    public static let calendar: Calendar = {
        var current = Calendar(identifier: .gregorian)
        current.timeZone = .gmt
        current.locale = Locale(identifier: "en_US_POSIX")
        return current
    }()
    public let seconds: Int
    public var valid: Bool { (Self.minimum...Self.maximum).contains(seconds) }
    public init(seconds: Int) { self.seconds = seconds }
    public init(date: Date) {
        let count = date.timeIntervalSince1970.rounded(.down)
        self.seconds = Int(exactly: count) ?? Int.min
    }
    public var date: Date { Date(timeIntervalSince1970: TimeInterval(seconds)) }
    public static func < (a: Self, b: Self) -> Bool { a.seconds < b.seconds }
    public func adding(_ delta: Int) throws -> Self {
        let (next, overflow) = seconds.addingReportingOverflow(delta)
        let result = Self(seconds: next)
        guard !overflow, valid, result.valid else { throw ScheduleError.invalidTime }
        return result
    }
    public static func local(_ date: Date = .now, zone: TimeZone = .current) -> Self {
        Self(date: date.addingTimeInterval(TimeInterval(zone.secondsFromGMT(for: date))))
    }
    public init?(stamp: String) {
        let digits = Array(stamp.utf8.prefix(20))
        guard digits.count == 19, digits[4] == 45, digits[7] == 45, digits[10] == 32, digits[13] == 58,
            digits[16] == 58
        else { return nil }
        func number(_ start: Int, _ end: Int) -> Int? {
            var value = 0
            for byte in digits[start..<end] {
                guard (48...57).contains(byte) else { return nil }
                value = value * 10 + Int(byte) - 48
            }
            return value
        }
        guard let year = number(0, 4), let month = number(5, 7), let day = number(8, 10),
            let hour = number(11, 13), let minute = number(14, 16), let second = number(17, 19)
        else { return nil }
        let components = DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute, second: second)
        guard components.isValidDate(in: Self.calendar), let value = Self.calendar.date(from: components) else {
            return nil
        }
        self.init(date: value)
        if !valid { return nil }
    }
    public var stamp: String {
        guard valid else { return "" }
        let c = Self.calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(
            format: "%04d-%02d-%02d %02d:%02d:%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0,
            c.minute ?? 0, c.second ?? 0)
    }
}
