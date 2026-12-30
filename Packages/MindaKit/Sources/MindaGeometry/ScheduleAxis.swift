import Foundation
import MindaCore

public struct ScheduleTick: Equatable, Sendable {
    public let date: ScheduleTime
    public let x: CGFloat
    public let label: String
}

/// A continuous time projection. Day length is fixed in the project's
/// floating clock. Month, quarter and year marks follow the calendar.
public struct ScheduleAxis: Sendable {
    public let start: ScheduleTime
    public let end: ScheduleTime
    public let width: CGFloat
    public let unit: ScheduleUnit
    public let percentage: Bool
    public private(set) var ticks = [ScheduleTick]()
    public var span: Int { end.seconds - start.seconds }
    private var extent: CGFloat { width - 48 }
    public init(start: ScheduleTime, end: ScheduleTime, width: CGFloat, options: ScheduleOptions) throws {
        guard (120...2_000_000).contains(width) else { throw ScheduleError.range }
        guard start.valid, end.valid, start <= end, options.valid else { throw ScheduleError.invalidTime }
        var first = min(start, options.origin ?? start, options.horizon ?? start)
        var last = max(end, options.origin ?? end, options.horizon ?? end)
        if last == first {
            let padding = max(60, (options.unit ?? .day).seconds / 2)
            first = ScheduleTime(seconds: max(ScheduleTime.minimum, start.seconds - padding))
            last = ScheduleTime(seconds: min(ScheduleTime.maximum, end.seconds + padding))
        }
        self.start = first
        self.end = last
        self.width = width
        percentage = options.percentage
        let room = min(2000, max(2, Int((width - 48) / 102)))
        let interval = max(1, (last.seconds - first.seconds) / room)
        unit = options.unit ?? ScheduleUnit.allCases.last(where: { $0.seconds <= interval * 2 }) ?? .minute
        if percentage {
            let divisions = room >= 10 ? 10 : room >= 5 ? 5 : 2
            for i in 0...divisions {
                let moment = try first.adding(i * span / divisions)
                ticks.append(ScheduleTick(date: moment, x: x(moment), label: "\(100*i/divisions)%"))
            }
        } else {
            let step = Self.spacing(request: CGFloat(interval) / CGFloat(unit.seconds))
            calendarLabels(step: step)
        }
    }

    public func x(_ date: ScheduleTime) -> CGFloat {
        24 + (CGFloat(date.seconds) - CGFloat(start.seconds)) / CGFloat(span) * extent
    }

    public func time(at x: CGFloat) throws -> ScheduleTime {
        guard let offset = Int(exactly: ((x - 24) / extent * CGFloat(span)).rounded()) else {
            throw ScheduleError.invalidTime
        }
        return try start.adding(offset)
    }
    public func shift(_ width: CGFloat, snap: Int = 1) throws -> Int {
        guard (1...ScheduleUnit.year.seconds).contains(snap),
            let value = Int(exactly: (width / extent * CGFloat(span) / CGFloat(snap)).rounded())
        else { throw ScheduleError.invalidTime }
        let result = value.multipliedReportingOverflow(by: snap)
        guard !result.overflow else { throw ScheduleError.invalidTime }
        return result.partialValue
    }

    private static func spacing(request: CGFloat) -> Int {
        let scale = pow(10.0, floor(log10(max(1, Double(request)))))
        for step in [1.0, 2.0, 3.0, 5.0, 10.0] where scale * step >= Double(request) * 0.98 {
            return max(1, Int(scale * step))
        }
        return 1
    }
    private mutating func calendarLabels(step: Int) {
        var calendar = ScheduleTime.calendar
        calendar.firstWeekday = 2
        let measure: Calendar.Component =
            switch unit {
            case .minute: .minute
            case .hour: .hour
            case .day: .day
            case .week: .weekOfYear
            case .month, .quarter: .month
            case .year: .year
            }
        var moment = calendar.dateInterval(of: measure, for: start.date)?.start ?? start.date
        if unit == .quarter {
            let offset = (calendar.component(.month, from: moment) - 1) % 3
            moment = calendar.date(byAdding: .month, value: -offset, to: moment) ?? moment
        }
        let dates = DateFormatter()
        dates.calendar = calendar
        dates.timeZone = .gmt
        let template: String =
            switch unit {
            case .minute, .hour: calendar.isDate(start.date, inSameDayAs: end.date) ? "Hm" : "MMMdHm"
            case .day, .week: span > ScheduleTime.day * 300 ? "MMMdyy" : "MMMd"
            case .month, .quarter: "MMMy"
            case .year: "y"
            }
        dates.setLocalizedDateFormatFromTemplate(template)
        let crossDay = (unit == .minute || unit == .hour) && !calendar.isDate(start.date, inSameDayAs: end.date)
        let clock = DateFormatter()
        clock.timeZone = .gmt
        clock.calendar = calendar
        clock.setLocalizedDateFormatFromTemplate("Hm")
        if crossDay { dates.setLocalizedDateFormatFromTemplate(span > 250 * ScheduleTime.day ? "MMMdyy" : "MMMd") }
        func label(_ date: Date) -> String {
            let calendarDate = dates.string(from: date)
            return crossDay ? calendarDate + " " + clock.string(from: date) : calendarDate
        }
        for _ in 0..<4096 {
            if moment > end.date { break }
            let value = ScheduleTime(date: moment)
            if value >= start {
                let position = x(value)
                if position - (ticks.last?.x ?? -1000) >= 50 {
                    let title =
                        unit == .quarter
                        ? "Q\((calendar.component(.month,from:moment)-1)/3+1) \(calendar.component(.year,from:moment))"
                        : label(moment)
                    ticks.append(ScheduleTick(date: value, x: position, label: title))
                }
            }
            guard
                let next = calendar.date(byAdding: measure, value: unit == .quarter ? step * 3 : step, to: moment),
                next > moment, next <= end.date
            else { break }
            moment = next
        }
        if ticks.count < 2 || width < 235 {
            if label(start.date) == label(end.date) {
                dates.setLocalizedDateFormatFromTemplate(
                    span < 60 ? "Hms" : span < ScheduleTime.day ? "HHmm" : "MMMdyy")
            }
            ticks = [start, end].map { ScheduleTick(date: $0, x: x($0), label: label($0.date)) }
        }
    }
}
