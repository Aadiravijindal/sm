import Foundation

/// All date math in the app funnels through this type so that tests can pin a
/// calendar/timezone and a "now", and so no view ever calls `Date()` directly.
struct AppClock {
    var now: @Sendable () -> Date
    var calendar: Calendar

    static func system(timeZone: TimeZone = .current) -> AppClock {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        cal.firstWeekday = 2 // Monday
        return AppClock(now: { Date() }, calendar: cal)
    }

    static func fixed(_ date: Date, timeZone: TimeZone = TimeZone(identifier: "UTC")!) -> AppClock {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        cal.firstWeekday = 2
        return AppClock(now: { date }, calendar: cal)
    }

    func startOfDay(_ date: Date) -> Date { calendar.startOfDay(for: date) }

    func endOfDay(_ date: Date) -> Date {
        calendar.date(byAdding: .day, value: 1, to: startOfDay(date)) ?? date
    }

    func day(_ date: Date) -> TimeWindow {
        TimeWindow(start: startOfDay(date), end: endOfDay(date))
    }

    func adding(days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    func adding(minutes: Int, to date: Date) -> Date {
        date.addingTimeInterval(TimeInterval(minutes) * 60)
    }

    func date(_ date: Date, atHour hour: Int, minute: Int = 0) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date) ?? date
    }

    func minutesSinceMidnight(_ date: Date) -> Int {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    func date(onDayOf day: Date, minutesSinceMidnight m: Int) -> Date {
        startOfDay(day).addingTimeInterval(TimeInterval(m) * 60)
    }

    func isSameDay(_ a: Date, _ b: Date) -> Bool { calendar.isDate(a, inSameDayAs: b) }

    func daysBetween(_ a: Date, _ b: Date) -> Int {
        calendar.dateComponents([.day], from: startOfDay(a), to: startOfDay(b)).day ?? 0
    }

    /// ISO weekday where Monday == 1 ... Sunday == 7.
    func weekday(_ date: Date) -> Int {
        let w = calendar.component(.weekday, from: date) // Sunday == 1
        return w == 1 ? 7 : w - 1
    }

    func startOfWeek(_ date: Date) -> Date {
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return calendar.date(from: comps) ?? startOfDay(date)
    }

    func days(from: Date, count: Int) -> [Date] {
        (0..<Swift.max(0, count)).compactMap { calendar.date(byAdding: .day, value: $0, to: startOfDay(from)) }
    }
}

enum Format {
    static func minutes(_ m: Int) -> String {
        let mins = Swift.max(0, m)
        if mins < 60 { return "\(mins)m" }
        let h = mins / 60
        let r = mins % 60
        return r == 0 ? "\(h)h" : "\(h)h \(r)m"
    }

    static func clock(_ date: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = .current
        f.setLocalizedDateFormatFromTemplate("j:mm")
        return f.string(from: date)
    }

    static func range(_ window: TimeWindow, calendar: Calendar = .current) -> String {
        "\(clock(window.start, calendar: calendar))–\(clock(window.end, calendar: calendar))"
    }

    static func weekdayShort(_ date: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.setLocalizedDateFormatFromTemplate("EEE")
        return f.string(from: date)
    }

    static func dayLabel(_ date: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.setLocalizedDateFormatFromTemplate("EEEE d MMM")
        return f.string(from: date)
    }

    static func relativeDay(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        if let t = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: t) { return "Tomorrow" }
        if let y = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: y) { return "Yesterday" }
        return dayLabel(date, calendar: calendar)
    }
}
