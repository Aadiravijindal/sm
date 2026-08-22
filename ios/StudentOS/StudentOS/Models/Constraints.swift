import Foundation

/// The constraint model attached to every schedulable thing in the app.
///
/// The scheduler never looks at "an event" or "a task" — it looks at a
/// `ConstraintSet`. That is what lets one solver handle lectures, gym sessions,
/// dinner with a friend and a half-finished compiler assignment.
struct ConstraintSet: Codable, Hashable {
    /// How much freedom the planner has.
    var flexibility: Flexibility = .flexible
    /// Does this matter?
    var importance: Importance = .normal
    /// Hard cutoff. Past this, the item is late.
    var deadline: Date?
    /// Never schedule before this instant.
    var earliestStart: Date?
    /// Never schedule after this instant.
    var latestEnd: Date?
    /// Preferred time of day, in minutes since midnight. Soft.
    var preferredStartMinute: Int?
    /// Only schedule on these ISO weekdays (1 = Monday). Empty means any.
    var allowedWeekdays: Set<Int> = []
    /// Only schedule inside these minute-of-day ranges. Empty means any.
    var allowedDayRanges: [MinuteRange] = []
    /// Items that must be finished before this one can start.
    var dependsOn: [UUID] = []
    /// Cognitive/physical demand, for energy matching.
    var demand: EnergyDemand = .medium
    /// Where it must happen; drives travel-time insertion.
    var location: PlaceRef?
    /// Smallest useful contiguous chunk, in minutes. Below this, splitting hurts.
    var minChunkMinutes: Int = 25
    /// Largest sensible contiguous chunk, in minutes.
    var maxChunkMinutes: Int = 90
    /// May the planner split this across multiple sittings?
    var splittable: Bool = true
    /// Minutes of protected gap required after this item (cool-down, travel, etc).
    var bufferAfterMinutes: Int = 0
    /// If true, the item is only offered when the user is in a matching mode.
    var requiresModes: Set<DayMode> = []
    /// Never schedule during the protected sleep window.
    var respectsSleepWindow: Bool = true

    static let `default` = ConstraintSet()

    /// A fixed, immovable commitment.
    static func fixed(importance: Importance = .high, demand: EnergyDemand = .medium) -> ConstraintSet {
        var c = ConstraintSet()
        c.flexibility = .fixed
        c.importance = importance
        c.demand = demand
        c.splittable = false
        return c
    }

    func allows(window: TimeWindow, calendar: Calendar) -> Bool {
        if let earliest = earliestStart, window.start < earliest { return false }
        if let latest = latestEnd, window.end > latest { return false }
        if let deadline, window.end > deadline { return false }
        if !allowedWeekdays.isEmpty {
            let w = calendar.component(.weekday, from: window.start)
            let iso = w == 1 ? 7 : w - 1
            if !allowedWeekdays.contains(iso) { return false }
        }
        if !allowedDayRanges.isEmpty {
            let startOfDay = calendar.startOfDay(for: window.start)
            let s = Int(window.start.timeIntervalSince(startOfDay) / 60)
            let e = Int(window.end.timeIntervalSince(startOfDay) / 60)
            let fits = allowedDayRanges.contains { $0.contains(startMinute: s, endMinute: e) }
            if !fits { return false }
        }
        return true
    }
}

/// A minute-of-day range, e.g. 9:00–17:00 is `MinuteRange(540, 1020)`.
/// Ranges may wrap past midnight (e.g. a 23:00–07:00 sleep window).
struct MinuteRange: Codable, Hashable {
    var start: Int
    var end: Int

    init(_ start: Int, _ end: Int) {
        self.start = start
        self.end = end
    }

    var wrapsMidnight: Bool { end <= start }

    var durationMinutes: Int { wrapsMidnight ? (1440 - start) + end : end - start }

    func contains(minute: Int) -> Bool {
        if wrapsMidnight { return minute >= start || minute < end }
        return minute >= start && minute < end
    }

    func contains(startMinute: Int, endMinute: Int) -> Bool {
        guard !wrapsMidnight else { return contains(minute: startMinute) && contains(minute: max(startMinute, endMinute - 1)) }
        return startMinute >= start && endMinute <= end
    }

    /// Materialises this range as concrete windows overlapping `day`.
    func windows(on day: Date, calendar: Calendar) -> [TimeWindow] {
        let midnight = calendar.startOfDay(for: day)
        func at(_ m: Int) -> Date { midnight.addingTimeInterval(TimeInterval(m) * 60) }
        if wrapsMidnight {
            return [
                TimeWindow(start: midnight, end: at(end)),
                TimeWindow(start: at(start), end: midnight.addingTimeInterval(86_400))
            ].filter { !$0.isEmpty }
        }
        return [TimeWindow(start: at(start), end: at(end))].filter { !$0.isEmpty }
    }
}

/// A place, with just enough structure to compute travel time.
struct PlaceRef: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var latitude: Double?
    var longitude: Double?
    /// Coarse grouping — the planner mostly cares "same campus or not".
    var zone: String?

    init(id: UUID = UUID(), name: String, latitude: Double? = nil, longitude: Double? = nil, zone: String? = nil) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.zone = zone
    }

    static func == (lhs: PlaceRef, rhs: PlaceRef) -> Bool {
        lhs.name.caseInsensitiveCompare(rhs.name) == .orderedSame
    }

    func hash(into hasher: inout Hasher) { hasher.combine(name.lowercased()) }
}
