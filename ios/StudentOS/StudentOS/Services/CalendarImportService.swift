import Foundation
import EventKit
import os

/// One-way import from the system calendar (which is where the university's
/// timetable feed usually already lives).
struct CalendarImportService {
    let clock: AppClock
    private let eventStore = EKEventStore()
    private let logger = Logger(subsystem: "com.studentos.app", category: "CalendarImport")

    func requestAccess() async -> Bool {
        do {
            if #available(iOS 17.0, *) {
                return try await eventStore.requestFullAccessToEvents()
            } else {
                return try await eventStore.requestAccess(to: .event)
            }
        } catch {
            logger.error("Calendar access denied: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func calendars() -> [EKCalendar] {
        eventStore.calendars(for: .event)
    }

    /// Imports events in a date range, classifying them so the scheduler knows
    /// what it may and may not move.
    func importEvents(
        from calendarIDs: [String],
        start: Date,
        days: Int,
        existing: [ScheduledEvent],
        courses: [Course]
    ) -> [ScheduledEvent] {
        let calendars = eventStore.calendars(for: .event).filter { calendarIDs.isEmpty || calendarIDs.contains($0.calendarIdentifier) }
        guard !calendars.isEmpty else { return [] }
        let end = clock.adding(days: days, to: start)
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: calendars)
        let existingExternalIDs = Set(existing.compactMap(\.externalID))

        return eventStore.events(matching: predicate).compactMap { ekEvent -> ScheduledEvent? in
            guard let startDate = ekEvent.startDate, let endDate = ekEvent.endDate, endDate > startDate else { return nil }
            let externalID = ekEvent.eventIdentifier ?? UUID().uuidString
            guard !existingExternalIDs.contains(externalID) else { return nil }

            let title = ekEvent.title ?? "Untitled"
            let category = Self.classify(title: title, notes: ekEvent.notes ?? "")
            var constraints = ConstraintSet.fixed(demand: category.defaultDemand)
            if let location = ekEvent.location, !location.isEmpty {
                constraints.location = PlaceRef(name: location)
            }
            let course = courses.first { course in
                title.localizedCaseInsensitiveContains(course.code) || title.localizedCaseInsensitiveContains(course.title)
            }

            return ScheduledEvent(
                title: title,
                notes: ekEvent.notes ?? "",
                category: category,
                window: TimeWindow(start: startDate, end: endDate),
                constraints: constraints,
                courseID: course?.id,
                externalID: externalID,
                sourceName: ekEvent.calendar?.title,
                isAllDay: ekEvent.isAllDay
            )
        }
    }

    static func classify(title: String, notes: String) -> EventCategory {
        let text = (title + " " + notes).lowercased()
        if text.contains("exam") || text.contains("test") || text.contains("midterm") || text.contains("final") { return .exam }
        if text.contains("lecture") { return .lecture }
        if text.contains("lab") || text.contains("practical") { return .lab }
        if text.contains("tutorial") || text.contains("seminar") || text.contains("workshop") { return .tutorial }
        if text.contains("gym") || text.contains("training") || text.contains("football") || text.contains("swim") { return .exercise }
        if text.contains("dinner") || text.contains("lunch") || text.contains("breakfast") { return .meal }
        if text.contains("meeting") || text.contains("call") || text.contains("standup") { return .meeting }
        if text.contains("dentist") || text.contains("doctor") || text.contains("gp") || text.contains("appointment") { return .appointment }
        if text.contains("train") || text.contains("flight") || text.contains("bus") { return .commute }
        return .appointment
    }
}
