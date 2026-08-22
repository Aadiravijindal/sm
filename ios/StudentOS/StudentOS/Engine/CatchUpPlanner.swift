import Foundation

/// Works out how to claw back a backlog without wrecking the week.
///
/// The rule it will not break: recovery never comes out of sleep.
struct CatchUpPlanner {
    let clock: AppClock

    struct Allocation: Identifiable, Hashable {
        var id: UUID = UUID()
        var date: Date
        var minutes: Int
        var freeMinutesThatDay: Int
    }

    struct Plan {
        var backlogMinutes: Int
        var allocations: [Allocation]
        var recoveredByDate: Date?
        var isFullyRecoverable: Bool
        var message: String
        var caveats: [String]
    }

    func plan(snapshot: AppSnapshot, now: Date, withinDays: Int = 7) -> Plan {
        let backlog = BacklogCalculator(clock: clock).backlogMinutes(snapshot: snapshot, now: now)
        guard backlog > 0 else {
            return Plan(
                backlogMinutes: 0,
                allocations: [],
                recoveredByDate: nil,
                isFullyRecoverable: true,
                message: "You're not behind.",
                caveats: []
            )
        }

        // How much genuinely free time exists on each of the next N days, with
        // sleep and fixed commitments already carved out.
        var capacity: [(date: Date, minutes: Int)] = []
        for offset in 0..<max(1, withinDays) {
            let day = clock.adding(days: offset, to: clock.startOfDay(now))
            let start = offset == 0 ? now : day
            let horizon = TimeWindow(start: start, end: clock.endOfDay(day))
            guard horizon.duration > 0 else { continue }
            let context = PlanningContext(snapshot: snapshot, clock: clock, now: start, horizon: horizon)
            let free = context.freeWindows().totalMinutes
            let alreadyPlanned = snapshot.plan(for: day, clock: clock)?
                .blocks.filter { $0.category.isAcademic && $0.window.start >= start }
                .reduce(0) { $0 + $1.minutes } ?? 0
            let headroom = max(0, min(free, context.totalWorkBudgetMinutes - alreadyPlanned))
            capacity.append((day, headroom))
        }

        // Spread the backlog proportionally to available headroom, capped so no
        // single day gets more than 40% of it — cramming is how people relapse.
        let totalHeadroom = capacity.reduce(0) { $0 + $1.minutes }
        var caveats: [String] = []
        var allocations: [Allocation] = []
        var remaining = backlog

        if totalHeadroom <= 0 {
            caveats.append("There is no free time in the next \(withinDays) days without cutting sleep or dropping a commitment.")
        } else {
            let perDayCap = max(30, Int(Double(backlog) * 0.4))
            for entry in capacity where entry.minutes > 0 {
                guard remaining > 0 else { break }
                let share = Int((Double(entry.minutes) / Double(totalHeadroom)) * Double(backlog))
                let minutes = min(remaining, min(perDayCap, min(share + 15, entry.minutes)))
                guard minutes >= 15 else { continue }
                allocations.append(Allocation(date: entry.date, minutes: minutes, freeMinutesThatDay: entry.minutes))
                remaining -= minutes
            }
        }

        let recoverable = remaining <= 0
        if !recoverable {
            caveats.append("\(Format.minutes(remaining)) can't be recovered this week. Something has to give — scope, a deadline, or a commitment.")
        }
        if !snapshot.preferences.study.allowWeekendCatchUp {
            caveats.append("Weekends are excluded because you asked me to keep them clear.")
        }

        let message: String
        if recoverable, let last = allocations.last {
            message = "You're \(Format.minutes(backlog)) behind. I can recover all of it by \(Format.relativeDay(last.date, now: now, calendar: clock.calendar).lowercased()) without touching your sleep."
        } else if allocations.isEmpty {
            message = "You're \(Format.minutes(backlog)) behind and there's nowhere sensible to put it."
        } else {
            message = "You're \(Format.minutes(backlog)) behind. I can recover \(Format.minutes(backlog - remaining)) of it this week."
        }

        return Plan(
            backlogMinutes: backlog,
            allocations: allocations,
            recoveredByDate: allocations.last?.date,
            isFullyRecoverable: recoverable,
            message: message,
            caveats: caveats
        )
    }

    /// Materialises the catch-up allocations as extra daily work budget, then
    /// replans. Returns the mutated snapshot.
    func apply(_ plan: Plan, to snapshot: AppSnapshot, now: Date) -> AppSnapshot {
        var working = snapshot
        // Catch-up is expressed as a temporary mode, not as fake tasks: the
        // scheduler already knows what is outstanding, it just needs permission
        // to use more of the week.
        working.modeOverride = .recovery
        working.modeOverrideExpiry = plan.recoveredByDate.map { clock.endOfDay($0) } ?? clock.endOfDay(now)
        let outcome = Replanner(clock: clock).replan(snapshot: working, now: now, horizonDays: 7, forcedMode: .recovery)
        for dayPlan in outcome.plans {
            if let index = working.plans.firstIndex(where: { clock.isSameDay($0.date, dayPlan.date) }) {
                working.plans[index] = dayPlan
            } else {
                working.plans.append(dayPlan)
            }
        }
        working.lastPlannedAt = now
        return working
    }
}
