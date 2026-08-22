import Foundation
@testable import StudentOS

enum Fixtures {
    /// Monday 2025-09-01, 08:00 UTC.
    static let monday: Date = {
        var components = DateComponents()
        components.year = 2025
        components.month = 9
        components.day = 1
        components.hour = 8
        components.timeZone = TimeZone(identifier: "UTC")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: components)!
    }()

    static func clock(_ now: Date = monday) -> AppClock { .fixed(now) }

    static func snapshot(now: Date = monday) -> AppSnapshot {
        var snapshot = AppSnapshot()
        snapshot.preferences.profile.onboardingCompleted = true
        snapshot.preferences.study.dayStartMinute = 7 * 60
        snapshot.preferences.study.dayEndMinute = 23 * 60
        snapshot.preferences.study.protectMealTimes = false
        snapshot.preferences.sleep.preferredBedtimeMinute = 23 * 60
        snapshot.preferences.sleep.preferredWakeMinute = 7 * 60
        snapshot.sleepRecords = [
            SleepRecord(
                date: AppClock.fixed(now).startOfDay(now),
                window: TimeWindow(start: now.addingTimeInterval(-9 * 3600), minutes: 8 * 60)
            )
        ]
        return snapshot
    }

    static func task(
        _ title: String,
        minutes: Int,
        deadlineHoursFromNow: Double? = nil,
        importance: Importance = .normal,
        demand: EnergyDemand = .medium,
        now: Date = monday
    ) -> WorkItem {
        var constraints = ConstraintSet()
        constraints.importance = importance
        constraints.demand = demand
        constraints.minChunkMinutes = 20
        constraints.maxChunkMinutes = 120
        if let hours = deadlineHoursFromNow {
            constraints.deadline = now.addingTimeInterval(hours * 3600)
        }
        return WorkItem(
            title: title,
            category: .study,
            constraints: constraints,
            estimatedMinutes: minutes,
            createdAt: now,
            updatedAt: now
        )
    }

    static func fixedEvent(_ title: String, startHour: Int, minutes: Int, now: Date = monday) -> ScheduledEvent {
        let clock = AppClock.fixed(now)
        let start = clock.date(onDayOf: now, minutesSinceMidnight: startHour * 60)
        return ScheduledEvent(
            title: title,
            category: .lecture,
            window: TimeWindow(start: start, minutes: minutes),
            constraints: .fixed()
        )
    }
}
