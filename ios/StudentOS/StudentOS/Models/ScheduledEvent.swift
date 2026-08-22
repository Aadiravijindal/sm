import Foundation

/// Something that happens at a concrete time: a lecture, an exam, dinner with a
/// friend, a dentist appointment.
///
/// Events are *committed* time. The scheduler treats `fixed` events as walls and
/// `soft` events as movable-at-a-cost.
struct ScheduledEvent: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var notes: String = ""
    var category: EventCategory = .appointment
    var window: TimeWindow
    var constraints: ConstraintSet = .fixed()

    /// Set when this event belongs to a course.
    var courseID: UUID?
    /// Set when this event was materialised from a recurrence rule.
    var seriesID: UUID?
    /// Set when this event came from an external calendar / LMS.
    var externalID: String?
    var sourceName: String?

    var isAllDay: Bool = false
    var isCancelled: Bool = false
    /// The user's own attendance record, filled from reality rather than plan.
    var attended: Bool?
    /// Travel time the planner should reserve before the event, in minutes.
    var travelBeforeMinutes: Int = 0
    var travelAfterMinutes: Int = 0
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        category: EventCategory = .appointment,
        window: TimeWindow,
        constraints: ConstraintSet = .fixed(),
        courseID: UUID? = nil,
        seriesID: UUID? = nil,
        externalID: String? = nil,
        sourceName: String? = nil,
        isAllDay: Bool = false,
        isCancelled: Bool = false,
        attended: Bool? = nil,
        travelBeforeMinutes: Int = 0,
        travelAfterMinutes: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.category = category
        self.window = window
        self.constraints = constraints
        self.courseID = courseID
        self.seriesID = seriesID
        self.externalID = externalID
        self.sourceName = sourceName
        self.isAllDay = isAllDay
        self.isCancelled = isCancelled
        self.attended = attended
        self.travelBeforeMinutes = travelBeforeMinutes
        self.travelAfterMinutes = travelAfterMinutes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// The footprint the event actually occupies, travel included.
    var occupiedWindow: TimeWindow {
        TimeWindow(
            start: window.start.addingTimeInterval(TimeInterval(-travelBeforeMinutes) * 60),
            end: window.end.addingTimeInterval(TimeInterval(travelAfterMinutes) * 60)
        )
    }

    var isRecordable: Bool {
        category == .lecture || category == .tutorial || category == .lab || category == .meeting
    }

    var durationMinutes: Int { window.minutes }
}

/// A repeating pattern that materialises into `ScheduledEvent`s.
struct RecurrenceRule: Codable, Hashable, Identifiable {
    enum Frequency: String, Codable, CaseIterable, Hashable {
        case daily, weekly, biweekly, monthly
    }

    var id: UUID = UUID()
    var frequency: Frequency = .weekly
    /// ISO weekdays, 1 = Monday. Used for `.weekly` / `.biweekly`.
    var weekdays: Set<Int> = []
    var startMinute: Int = 9 * 60
    var durationMinutes: Int = 60
    var startDate: Date
    var endDate: Date?
    /// Dates (start-of-day) on which this series does not occur.
    var exceptions: Set<Date> = []

    func occurrences(in range: TimeWindow, clock: AppClock) -> [TimeWindow] {
        var out: [TimeWindow] = []
        let cal = clock.calendar
        var day = clock.startOfDay(max(startDate, range.start))
        let hardEnd = min(endDate ?? range.end, range.end)
        let anchorWeek = clock.startOfWeek(startDate)
        var guardCount = 0
        while day < hardEnd && guardCount < 1000 {
            guardCount += 1
            defer { day = clock.adding(days: 1, to: day) }
            if exceptions.contains(clock.startOfDay(day)) { continue }
            let matches: Bool
            switch frequency {
            case .daily:
                matches = true
            case .weekly:
                matches = weekdays.contains(clock.weekday(day))
            case .biweekly:
                let weeks = cal.dateComponents([.weekOfYear], from: anchorWeek, to: clock.startOfWeek(day)).weekOfYear ?? 0
                matches = weekdays.contains(clock.weekday(day)) && weeks % 2 == 0
            case .monthly:
                matches = cal.component(.day, from: day) == cal.component(.day, from: startDate)
            }
            guard matches else { continue }
            let start = clock.date(onDayOf: day, minutesSinceMidnight: startMinute)
            let window = TimeWindow(start: start, minutes: durationMinutes)
            if window.overlaps(range) { out.append(window) }
        }
        return out
    }
}

/// A recurring commitment definition: "Databases, Mon+Wed 10:00, room CS-3".
struct EventSeries: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var category: EventCategory = .lecture
    var courseID: UUID?
    var location: PlaceRef?
    var rule: RecurrenceRule
    var constraints: ConstraintSet = .fixed()
    var isActive: Bool = true

    func materialise(in range: TimeWindow, clock: AppClock) -> [ScheduledEvent] {
        guard isActive else { return [] }
        return rule.occurrences(in: range, clock: clock).map { window in
            var c = constraints
            c.location = location
            return ScheduledEvent(
                id: deterministicID(for: window),
                title: title,
                category: category,
                window: window,
                constraints: c,
                courseID: courseID,
                seriesID: id
            )
        }
    }

    /// Stable identity per occurrence so regenerating the calendar does not
    /// orphan recordings, attendance or notes attached to a specific class.
    ///
    /// Uses FNV-1a rather than `Hasher`, whose seed changes every launch.
    private func deterministicID(for window: TimeWindow) -> UUID {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        func mix(_ byte: UInt8) {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        withUnsafeBytes(of: id.uuid) { raw in
            for byte in raw { mix(byte) }
        }
        let seconds = Int64(window.start.timeIntervalSince1970.rounded())
        withUnsafeBytes(of: seconds.littleEndian) { raw in
            for byte in raw { mix(byte) }
        }

        var bytes = [UInt8](repeating: 0, count: 16)
        withUnsafeBytes(of: id.uuid) { raw in
            for i in 0..<8 { bytes[i] = raw[i] }
        }
        withUnsafeBytes(of: hash.littleEndian) { raw in
            for i in 0..<8 { bytes[8 + i] = raw[i] }
        }
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}
