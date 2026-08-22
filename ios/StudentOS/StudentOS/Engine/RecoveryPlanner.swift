import Foundation

/// "My day went to shit." — the single most important button in the app.
///
/// It never scolds, never asks the user to repair the timetable by hand, and it
/// always produces a plan that is achievable *from now*, not from the morning
/// they already lost.
struct RecoveryPlanner {
    let clock: AppClock

    enum Situation: String, CaseIterable, Identifiable, Hashable {
        case sleptLate
        case lostHours
        case exhausted
        case unexpectedPlans
        case tookLonger
        case classCancelled
        case unwell
        case somethingElse

        var id: String { rawValue }

        var title: String {
            switch self {
            case .sleptLate: return "Slept through the morning"
            case .lostHours: return "Lost several hours"
            case .exhausted: return "Running on empty"
            case .unexpectedPlans: return "Something came up"
            case .tookLonger: return "Everything took longer"
            case .classCancelled: return "A class was cancelled"
            case .unwell: return "Feeling ill"
            case .somethingElse: return "Something else"
            }
        }

        var symbol: String {
            switch self {
            case .sleptLate: return "bed.double"
            case .lostHours: return "hourglass"
            case .exhausted: return "battery.25"
            case .unexpectedPlans: return "person.2"
            case .tookLonger: return "clock.arrow.circlepath"
            case .classCancelled: return "xmark.square"
            case .unwell: return "cross.case"
            case .somethingElse: return "ellipsis.circle"
            }
        }

        var impliedMode: DayMode {
            switch self {
            case .sleptLate, .lostHours, .tookLonger: return .recovery
            case .exhausted, .unwell: return .exhausted
            case .unexpectedPlans: return .recovery
            case .classCancelled: return .free
            case .somethingElse: return .recovery
            }
        }
    }

    struct Recovery {
        var snapshot: AppSnapshot
        var plans: [DayPlan]
        var mode: DayMode
        /// The reassuring, factual message shown to the user.
        var message: String
        var bullets: [String]
        /// Work that could not be recovered today, and when it landed instead.
        var pushedForward: [DayPlan.DeferredItem]
    }

    /// Rebuilds the rest of the day (and the next few) after reality broke.
    func recover(
        snapshot: AppSnapshot,
        now: Date,
        situation: Situation,
        note: String = "",
        lostWindow: TimeWindow? = nil
    ) -> Recovery {
        var working = snapshot

        // 1. Record what actually happened. Reality, not blame.
        if let lost = lostWindow {
            working.reality.append(RealityEntry(
                kind: situation == .sleptLate ? .slept : .interrupted,
                window: lost,
                note: note.isEmpty ? situation.title : note,
                source: "recovery"
            ))
            if situation == .sleptLate {
                working.sleepRecords.append(SleepRecord(
                    date: clock.startOfDay(now),
                    window: lost,
                    source: "recovery"
                ))
            }
        }

        // 2. Mark everything the plan claimed would happen, and didn't, as missed.
        var missedMinutes = 0
        if let index = working.plans.firstIndex(where: { clock.isSameDay($0.date, now) }) {
            for blockIndex in working.plans[index].blocks.indices {
                var block = working.plans[index].blocks[blockIndex]
                guard block.outcome == .planned else { continue }
                let elapsed = block.window.end <= now
                let insideLoss = lostWindow.map { $0.overlaps(block.window) } ?? false
                guard elapsed || insideLoss else { continue }
                if block.flexibility == .fixed && block.category.isAcademic {
                    block.outcome = .missed
                } else {
                    block.outcome = .skipped
                }
                missedMinutes += block.category.isAcademic ? block.minutes : 0
                working.plans[index].blocks[blockIndex] = block
            }
        }

        // 3. Adjust the mode, and for exhaustion, protect the human first.
        let mode = situation.impliedMode
        working.modeOverride = mode
        working.modeOverrideExpiry = clock.endOfDay(now)

        if situation == .exhausted || situation == .unwell || situation == .sleptLate {
            working.preferences.sleep.targetMinutes = max(
                working.preferences.sleep.targetMinutes,
                situation == .sleptLate ? 8 * 60 : 8 * 60 + 30
            )
        }

        // 4. Replan everything that is left.
        let outcome = Replanner(clock: clock).replan(
            snapshot: working, now: now, horizonDays: 7, forcedMode: mode
        )
        for plan in outcome.plans {
            if let index = working.plans.firstIndex(where: { clock.isSameDay($0.date, plan.date) }) {
                working.plans[index] = plan
            } else {
                working.plans.append(plan)
            }
        }
        working.lastPlannedAt = now

        // 5. Say something calm and true.
        let (message, bullets) = narrate(
            situation: situation,
            missedMinutes: missedMinutes,
            outcome: outcome,
            snapshot: working,
            now: now
        )

        return Recovery(
            snapshot: working,
            plans: outcome.plans,
            mode: mode,
            message: message,
            bullets: bullets,
            pushedForward: outcome.today?.deferred ?? []
        )
    }

    private func narrate(
        situation: Situation,
        missedMinutes: Int,
        outcome: Replanner.Outcome,
        snapshot: AppSnapshot,
        now: Date
    ) -> (String, [String]) {
        var bullets: [String] = []
        let today = outcome.today

        if let today {
            let remaining = today.blocks
                .filter { $0.window.start >= now && $0.category.isAcademic }
                .reduce(0) { $0 + $1.minutes }
            if remaining > 0 {
                bullets.append("\(Format.minutes(remaining)) of work left today, rearranged around what you've actually got.")
            } else {
                bullets.append("Nothing academic left today. That's deliberate.")
            }

            for change in today.changes.prefix(4) {
                bullets.append("\(change.title): \(change.detail.lowercased())")
            }

            if let sleep = today.sleepWindow {
                bullets.append("Sleep protected from \(Format.clock(sleep.start, calendar: clock.calendar)).")
            }
        }

        let risks = RiskEngine(clock: clock).assess(snapshot: snapshot, now: now).filter { $0.level >= .high }
        if risks.isEmpty {
            bullets.append("Nothing has become overdue because of this.")
        } else {
            bullets.append("Still at risk: \(risks.prefix(2).map(\.title).joined(separator: ", ")).")
        }

        let message: String
        switch situation {
        case .sleptLate:
            message = "Your morning changed. I've rebuilt the rest of the day around it."
        case .lostHours:
            message = "You lost \(missedMinutes > 0 ? Format.minutes(missedMinutes) : "a chunk of the day"). Here's what's left, reordered."
        case .exhausted, .unwell:
            message = "You're depleted, so I've cut the load rather than shuffling it. Sleep is protected."
        case .unexpectedPlans:
            message = "Plans happen. I've moved what can move and told you what it cost."
        case .tookLonger:
            message = "Your estimate was off — I've adjusted it and reflowed everything after it."
        case .classCancelled:
            message = "That's free time now. Here's the best use of it."
        case .somethingElse:
            message = "Understood. The rest of the day is rebuilt."
        }

        return (message, bullets)
    }
}
