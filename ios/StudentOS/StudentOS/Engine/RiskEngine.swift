import Foundation

/// Answers "is this actually going to get done?" — with the reasoning shown.
struct RiskEngine {
    let clock: AppClock

    struct Assessment: Identifiable, Hashable {
        var id: UUID
        var title: String
        var level: RiskLevel
        var remainingMinutes: Int
        var scheduledMinutes: Int
        var availableMinutes: Int
        var deadline: Date?
        var reasons: [String]
        var recommendation: String?
        var courseID: UUID?

        var shortfallMinutes: Int { max(0, remainingMinutes - scheduledMinutes) }
    }

    func assess(snapshot: AppSnapshot, now: Date, horizonDays: Int = 14) -> [Assessment] {
        snapshot.workItems
            .filter { $0.isOpen && $0.deadline != nil }
            .compactMap { assess(item: $0, snapshot: snapshot, now: now, horizonDays: horizonDays) }
            .sorted { lhs, rhs in
                if lhs.level != rhs.level { return lhs.level > rhs.level }
                return (lhs.deadline ?? .distantFuture) < (rhs.deadline ?? .distantFuture)
            }
    }

    func assess(item: WorkItem, snapshot: AppSnapshot, now: Date, horizonDays: Int = 14) -> Assessment? {
        guard let deadline = item.deadline, item.isOpen else { return nil }

        let corrected = snapshot.estimation.corrected(minutes: item.rawRemainingMinutes, category: item.category)
        let scheduled = scheduledMinutes(for: item.id, snapshot: snapshot, before: deadline, after: now)
        let available = availableMinutes(snapshot: snapshot, from: now, to: deadline)

        var reasons: [String] = []
        reasons.append("\(Format.minutes(corrected)) of work left")
        let days = clock.daysBetween(now, deadline)
        reasons.append(days <= 0 ? "Due today" : "\(days) day\(days == 1 ? "" : "s") until the deadline")
        reasons.append("\(Format.minutes(scheduled)) currently scheduled")

        if corrected != item.rawRemainingMinutes {
            let pct = Int(((Double(corrected) / Double(max(1, item.rawRemainingMinutes))) - 1) * 100)
            if pct > 5 { reasons.append("Similar work has historically taken you about \(pct)% longer than you expect") }
        }

        let level = level(remaining: corrected, scheduled: scheduled, available: available, hoursLeft: deadline.timeIntervalSince(now) / 3600)

        var recommendation: String?
        let shortfall = max(0, corrected - scheduled)
        if shortfall > 0 {
            if available >= corrected {
                recommendation = "Add \(Format.minutes(shortfall)) before \(Format.relativeDay(deadline, now: now, calendar: clock.calendar).lowercased())."
            } else {
                recommendation = "There isn't enough free time left. Cut scope, ask for an extension, or move something else."
            }
        } else if level >= .medium {
            recommendation = "It's scheduled, but there's no slack. Protect those sessions."
        }

        return Assessment(
            id: item.id,
            title: item.title,
            level: level,
            remainingMinutes: corrected,
            scheduledMinutes: scheduled,
            availableMinutes: available,
            deadline: deadline,
            reasons: reasons,
            recommendation: recommendation,
            courseID: item.courseID
        )
    }

    private func level(remaining: Int, scheduled: Int, available: Int, hoursLeft: Double) -> RiskLevel {
        if remaining <= 0 { return .none }
        if available < remaining { return .critical }
        if hoursLeft <= 0 { return .critical }

        let coverage = Double(scheduled) / Double(remaining)          // is it planned?
        let slack = Double(available - remaining) / Double(remaining) // is there room to fail?

        switch (coverage, slack) {
        case let (c, s) where c >= 1 && s >= 1: return .none
        case let (c, s) where c >= 1 && s >= 0.35: return .low
        case let (c, s) where c >= 0.75 && s >= 0.25: return .low
        case let (c, s) where c >= 0.5 || s >= 0.5: return .medium
        case let (_, s) where s >= 0.15: return .high
        default: return .critical
        }
    }

    /// Minutes already planned for this item between `after` and `before`.
    func scheduledMinutes(for workItemID: UUID, snapshot: AppSnapshot, before: Date, after: Date) -> Int {
        snapshot.plans
            .flatMap(\.blocks)
            .filter { $0.workItemID == workItemID }
            .filter { $0.window.start >= after && $0.window.end <= before }
            .filter { $0.outcome == .planned || $0.outcome == .inProgress }
            .reduce(0) { $0 + $1.minutes }
    }

    /// Free minutes physically available between two instants, after fixed
    /// commitments and protected sleep.
    func availableMinutes(snapshot: AppSnapshot, from: Date, to: Date) -> Int {
        guard to > from else { return 0 }
        let horizon = TimeWindow(start: from, end: to)
        let context = PlanningContext(snapshot: snapshot, clock: clock, now: from, horizon: horizon)
        return context.freeWindows().totalMinutes
    }

    /// A one-line answer to "why is this week so bad?".
    func weekPressure(snapshot: AppSnapshot, now: Date) -> String {
        let assessments = assess(snapshot: snapshot, now: now, horizonDays: 7)
        let atRisk = assessments.filter { $0.level >= .high }
        let totalWork = assessments.reduce(0) { $0 + $1.remainingMinutes }
        let available = availableMinutes(snapshot: snapshot, from: now, to: clock.adding(days: 7, to: now))
        if atRisk.isEmpty && totalWork < available / 2 {
            return "This week has room in it. \(Format.minutes(totalWork)) of work against \(Format.minutes(available)) of free time."
        }
        if available <= 0 {
            return "Your week is completely booked with fixed commitments."
        }
        let load = Int((Double(totalWork) / Double(available)) * 100)
        var sentence = "\(Format.minutes(totalWork)) of work against \(Format.minutes(available)) of free time — that's \(load)% of everything you have."
        if !atRisk.isEmpty {
            sentence += " \(atRisk.count) item\(atRisk.count == 1 ? " is" : "s are") genuinely at risk: \(atRisk.prefix(3).map(\.title).joined(separator: ", "))."
        }
        return sentence
    }
}
