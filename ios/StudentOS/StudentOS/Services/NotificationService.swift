import Foundation
import UserNotifications
import os

/// Local notifications only — nothing about the user's day leaves the device to
/// deliver a reminder.
actor NotificationService {
    static let shared = NotificationService()

    private let center = UNUserNotificationCenter.current()
    private let logger = Logger(subsystem: "com.studentos.app", category: "Notifications")
    private var authorised = false

    func requestAuthorisation() async -> Bool {
        do {
            authorised = try await center.requestAuthorization(options: [.alert, .sound, .badge, .timeSensitive])
            return authorised
        } catch {
            logger.error("Authorisation failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func cancelAll() async {
        center.removeAllPendingNotificationRequests()
    }

    /// Rebuilds the whole notification schedule from the current plan. Called
    /// after every replan, because a stale reminder is worse than none.
    func reschedule(from snapshot: AppSnapshot, clock: AppClock) async {
        let prefs = snapshot.preferences.notifications
        center.removeAllPendingNotificationRequests()
        guard prefs.enabled else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let now = clock.now()
        var requests: [UNNotificationRequest] = []

        // Classes and fixed commitments.
        if prefs.classReminders {
            for event in snapshot.events where !event.isCancelled && event.window.start > now {
                guard event.constraints.flexibility == .fixed else { continue }
                guard clock.daysBetween(now, event.window.start) <= 2 else { continue }
                let fireDate = event.window.start.addingTimeInterval(TimeInterval(-(prefs.minutesBeforeClass + event.travelBeforeMinutes)) * 60)
                guard fireDate > now, !isQuiet(fireDate, prefs: prefs, clock: clock) else { continue }
                requests.append(make(
                    id: "event-\(event.id.uuidString)",
                    title: event.title,
                    body: event.travelBeforeMinutes > 0
                        ? "Leave now — \(Format.minutes(event.travelBeforeMinutes)) to get there."
                        : "Starts at \(Format.clock(event.window.start, calendar: clock.calendar)).",
                    date: fireDate,
                    timeSensitive: true
                ))
            }
        }

        // Planned blocks for today and tomorrow.
        if prefs.blockStartReminders {
            for plan in snapshot.plans where plan.date >= clock.startOfDay(now) && clock.daysBetween(now, plan.date) <= 1 {
                for block in plan.blocks where block.outcome == .planned && block.category != .buffer {
                    let fireDate = block.window.start.addingTimeInterval(TimeInterval(-prefs.minutesBeforeBlock) * 60)
                    guard fireDate > now, !isQuiet(fireDate, prefs: prefs, clock: clock) else { continue }
                    requests.append(make(
                        id: "block-\(block.id.uuidString)",
                        title: block.title,
                        body: "\(Format.minutes(block.minutes)) · \(block.demand.title)",
                        date: fireDate
                    ))
                }
            }
        }

        // Deadline risk: one honest warning, not a drip feed.
        if prefs.deadlineRiskAlerts {
            let risks = RiskEngine(clock: clock).assess(snapshot: snapshot, now: now).filter { $0.level >= .high }
            if let worst = risks.first {
                let fireDate = clock.date(onDayOf: now, minutesSinceMidnight: snapshot.preferences.study.morningBriefMinute)
                if fireDate > now {
                    requests.append(make(
                        id: "risk-\(worst.id.uuidString)",
                        title: "\(worst.title) is at risk",
                        body: worst.recommendation ?? "\(Format.minutes(worst.shortfallMinutes)) unscheduled before the deadline.",
                        date: fireDate
                    ))
                }
            }
        }

        // Morning brief and evening review.
        if snapshot.preferences.study.wantsMorningBrief {
            requests.append(makeDaily(
                id: "morning-brief",
                title: "Today, rebuilt",
                body: snapshot.plan(for: now, clock: clock)?.summary ?? "Open StudentOS for your plan.",
                minute: snapshot.preferences.study.morningBriefMinute,
                clock: clock
            ))
        }
        if snapshot.preferences.study.wantsEveningReview {
            requests.append(makeDaily(
                id: "evening-review",
                title: "How did today actually go?",
                body: "Thirty seconds now makes tomorrow's plan much better.",
                minute: snapshot.preferences.study.eveningReviewMinute,
                clock: clock
            ))
        }

        // Bedtime, when the user is in sleep debt.
        if prefs.bedtimeNudge {
            let debt = snapshot.preferences.sleep.debtMinutes(records: snapshot.sleepRecords, now: now, clock: clock)
            if debt > 60 {
                requests.append(makeDaily(
                    id: "bedtime",
                    title: "Wind down",
                    body: "You're carrying \(Format.minutes(debt)) of sleep debt. Tonight is the cheapest place to pay it back.",
                    minute: max(0, snapshot.preferences.sleep.preferredBedtimeMinute - 45),
                    clock: clock
                ))
            }
        }

        // Reviews due.
        if prefs.reviewDue {
            let due = snapshot.reviewItems.filter { $0.isDue(now: clock.adding(days: 1, to: now)) }
            if !due.isEmpty {
                requests.append(makeDaily(
                    id: "reviews-due",
                    title: "\(due.count) topic\(due.count == 1 ? "" : "s") ready for review",
                    body: "Short session, big retention payoff.",
                    minute: 18 * 60,
                    clock: clock
                ))
            }
        }

        for request in requests.prefix(60) {
            do { try await center.add(request) } catch {
                logger.error("Could not schedule \(request.identifier, privacy: .public)")
            }
        }
    }

    private func isQuiet(_ date: Date, prefs: NotificationPreferences, clock: AppClock) -> Bool {
        prefs.quietHours.contains(minute: clock.minutesSinceMidnight(date))
    }

    private func make(id: String, title: String, body: String, date: Date, timeSensitive: Bool = false) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        if timeSensitive { content.interruptionLevel = .timeSensitive }
        let interval = max(1, date.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    private func makeDaily(id: String, title: String, body: String, minute: Int, clock: AppClock) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        var components = DateComponents()
        components.hour = minute / 60
        components.minute = minute % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }
}
