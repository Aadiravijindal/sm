import Foundation

/// The scheduler does not have one objective function. It has several, and the
/// current `DayMode` selects which one is in force. Recovery is not "normal but
/// sadder" — it optimises for a genuinely different thing.
struct StrategyWeights: Hashable {
    var urgency: Double = 1.0
    var importance: Double = 1.0
    var energyFit: Double = 1.0
    var preference: Double = 0.6
    var continuity: Double = 0.4
    var wellbeing: Double = 1.0
    var academicBias: Double = 1.0
    var leisureBias: Double = 1.0

    /// Hard ceilings for the day, as multipliers on the user's own limits.
    var deepWorkBudgetMultiplier: Double = 1.0
    var totalWorkBudgetMultiplier: Double = 1.0
    /// Extra minutes added to the protected sleep window.
    var extraSleepMinutes: Int = 0
    /// Longest single sitting the mode will tolerate.
    var maxChunkCeiling: Int = 120
    /// May the planner drop soft commitments to make room?
    var mayDisplaceSoftCommitments: Bool = false
    /// Minimum minutes of non-work time the planner must leave in the day.
    var minimumSlackMinutes: Int = 60

    static func forMode(_ mode: DayMode) -> StrategyWeights {
        var w = StrategyWeights()
        switch mode {
        case .normal:
            break
        case .recovery:
            w.urgency = 1.6
            w.importance = 1.4
            w.energyFit = 0.9
            w.preference = 0.3
            w.leisureBias = 0.5
            w.totalWorkBudgetMultiplier = 1.15
            w.mayDisplaceSoftCommitments = true
            w.minimumSlackMinutes = 45
        case .exhausted:
            w.urgency = 1.2
            w.energyFit = 1.6
            w.wellbeing = 2.4
            w.deepWorkBudgetMultiplier = 0.45
            w.totalWorkBudgetMultiplier = 0.6
            w.extraSleepMinutes = 60
            w.maxChunkCeiling = 50
            w.minimumSlackMinutes = 120
        case .exam:
            w.academicBias = 2.0
            w.importance = 1.5
            w.energyFit = 1.3
            w.leisureBias = 0.4
            w.deepWorkBudgetMultiplier = 1.2
            w.mayDisplaceSoftCommitments = true
        case .deadline:
            w.urgency = 2.4
            w.importance = 1.2
            w.energyFit = 0.8
            w.preference = 0.2
            w.leisureBias = 0.35
            w.totalWorkBudgetMultiplier = 1.25
            w.mayDisplaceSoftCommitments = true
            w.minimumSlackMinutes = 30
        case .free:
            w.preference = 1.2
            w.energyFit = 1.2
            w.leisureBias = 1.3
            w.minimumSlackMinutes = 90
        case .travel:
            w.energyFit = 0.7
            w.deepWorkBudgetMultiplier = 0.3
            w.maxChunkCeiling = 45
            w.preference = 0.4
        }
        return w
    }
}

/// Works out which mode the user is *actually* in, from evidence rather than
/// from them remembering to flip a switch.
struct ModeDetector {
    let clock: AppClock

    struct Detection {
        var mode: DayMode
        var confidence: Double
        var reasons: [String]
    }

    func detect(snapshot: AppSnapshot, now: Date) -> Detection {
        if let override = snapshot.modeOverride {
            let expired = snapshot.modeOverrideExpiry.map { $0 < now } ?? false
            if !expired {
                return Detection(mode: override, confidence: 1, reasons: ["You set this mode yourself."])
            }
        }

        var reasons: [String] = []
        var scores: [DayMode: Double] = [:]

        // Exhaustion, from sleep.
        let depletion = snapshot.preferences.sleep.depletion(
            records: snapshot.sleepRecords, now: now, clock: clock
        )
        if depletion > 0.45 {
            scores[.exhausted, default: 0] += depletion * 2
            let lastNight = snapshot.sleepRecords.sorted { $0.date > $1.date }.first
            if let lastNight {
                reasons.append("You slept \(Format.minutes(lastNight.minutes)) last night.")
            } else {
                reasons.append("Your recent sleep is well below target.")
            }
        }

        // Imminent exams.
        if let exam = snapshot.nextExam(after: now) {
            let days = clock.daysBetween(now, exam.date)
            if days <= 7 {
                scores[.exam, default: 0] += Double(8 - days) / 4.0
                reasons.append("\(exam.title) is \(days <= 0 ? "today" : "in \(days) day\(days == 1 ? "" : "s")").")
            }
        }

        // Hard deadlines in the next 48 hours with meaningful work left.
        let soon = snapshot.upcomingDeadlines(from: now, within: 2, clock: clock)
        let soonMinutes = soon.reduce(0) { $0 + $1.rawRemainingMinutes }
        if soonMinutes > 90 {
            scores[.deadline, default: 0] += min(3, Double(soonMinutes) / 180.0)
            reasons.append("\(Format.minutes(soonMinutes)) of work is due within 48 hours.")
        }

        // Backlog, from plan-vs-reality over the last week.
        let backlog = BacklogCalculator(clock: clock).backlogMinutes(snapshot: snapshot, now: now)
        if backlog > 120 {
            scores[.recovery, default: 0] += min(3, Double(backlog) / 180.0)
            reasons.append("You're \(Format.minutes(backlog)) behind on the last week.")
        }

        // Unexpected free time: the plan for right now is empty and the day is open.
        if let plan = snapshot.plan(for: now, clock: clock) {
            let rest = TimeWindow(start: now, end: clock.endOfDay(now))
            let planned = plan.blocks(overlapping: rest).reduce(0) { $0 + $1.minutes }
            let available = rest.minutes
            if available > 180 && planned < available / 4 {
                scores[.free, default: 0] += 1.2
                reasons.append("Most of the rest of today is unplanned.")
            }
        }

        guard let best = scores.max(by: { $0.value < $1.value }), best.value > 0.8 else {
            return Detection(mode: .normal, confidence: 0.5, reasons: reasons.isEmpty ? ["Nothing unusual today."] : reasons)
        }
        return Detection(mode: best.key, confidence: min(1, best.value / 3), reasons: reasons)
    }
}

/// How far behind the user is, measured as planned-but-not-done academic work.
struct BacklogCalculator {
    let clock: AppClock

    func backlogMinutes(snapshot: AppSnapshot, now: Date, lookbackDays: Int = 7) -> Int {
        let start = clock.adding(days: -lookbackDays, to: clock.startOfDay(now))
        var missed = 0
        for plan in snapshot.plans where plan.date >= start && plan.date < clock.startOfDay(now) {
            for block in plan.blocks where block.category.isAcademic {
                switch block.outcome {
                case .missed, .skipped:
                    missed += block.minutes
                case .partiallyCompleted:
                    missed += max(0, block.minutes - block.completedMinutes)
                default:
                    break
                }
            }
        }
        // Today's already-elapsed, un-actioned blocks count too.
        if let today = snapshot.plan(for: now, clock: clock) {
            for block in today.blocks where block.category.isAcademic && block.window.end <= now {
                if block.outcome == .planned { missed += block.minutes }
                if block.outcome == .partiallyCompleted { missed += max(0, block.minutes - block.completedMinutes) }
            }
        }
        return missed
    }
}
