import Foundation

/// The "what should I do right now?" brain.
///
/// It answers with one recommendation, three alternatives, and — crucially —
/// the reasoning, so the student can disagree with it intelligently.
struct NowEngine {
    let clock: AppClock

    struct Suggestion: Identifiable, Hashable {
        var id: UUID = UUID()
        var title: String
        var subtitle: String
        var estimatedMinutes: Int
        var demand: EnergyDemand
        var category: EventCategory
        var courseID: UUID?
        var workItemID: UUID?
        var reviewItemIDs: [UUID] = []
        var reasons: [String] = []
        var score: Double = 0
        var isRest: Bool = false
    }

    struct NowState: Hashable {
        /// The thing happening right now, if anything.
        var currentBlock: ScheduleBlock?
        /// The next immovable commitment.
        var nextFixed: ScheduledEvent?
        /// Free time until the next fixed thing.
        var freeWindow: TimeWindow?
        var mode: DayMode
        var modeReasons: [String]
        var headline: String
        var suggestions: [Suggestion]
        var sleepDebtMinutes: Int
        var focusRightNow: Double
    }

    func state(snapshot: AppSnapshot, now: Date) -> NowState {
        let detection = ModeDetector(clock: clock).detect(snapshot: snapshot, now: now)
        let plan = snapshot.plan(for: now, clock: clock)
        let current = plan?.blocks.first { $0.window.contains(now) && $0.category != .buffer }

        let nextFixed = snapshot.events
            .filter { !$0.isCancelled && $0.constraints.flexibility == .fixed && $0.window.start > now }
            .min { $0.window.start < $1.window.start }

        let endOfFree = nextFixed.map { $0.window.start.addingTimeInterval(TimeInterval(-$0.travelBeforeMinutes) * 60) }
            ?? clock.date(onDayOf: now, minutesSinceMidnight: snapshot.preferences.study.dayEndMinute)
        let freeWindow = endOfFree > now ? TimeWindow(start: now, end: endOfFree) : nil

        let suggestions = suggest(
            snapshot: snapshot,
            now: now,
            window: freeWindow ?? TimeWindow(start: now, minutes: 30),
            mode: detection.mode
        )

        let debt = snapshot.preferences.sleep.debtMinutes(records: snapshot.sleepRecords, now: now, clock: clock)
        let focus = snapshot.energyProfile.focus(at: now, calendar: clock.calendar)

        return NowState(
            currentBlock: current,
            nextFixed: nextFixed,
            freeWindow: freeWindow,
            mode: detection.mode,
            modeReasons: detection.reasons,
            headline: headline(current: current, freeWindow: freeWindow, nextFixed: nextFixed, now: now, mode: detection.mode),
            suggestions: suggestions,
            sleepDebtMinutes: debt,
            focusRightNow: focus
        )
    }

    /// Free-time capture: given exactly this much time, what is worth doing?
    func suggest(snapshot: AppSnapshot, now: Date, window: TimeWindow, mode: DayMode? = nil) -> [Suggestion] {
        let horizon = TimeWindow(start: now, end: max(window.end, clock.adding(days: 3, to: now)))
        let context = PlanningContext(snapshot: snapshot, clock: clock, now: now, horizon: horizon, mode: mode)
        let scorer = ScoringModel(context: context)
        let state = ScoringModel.PlacementState()
        let available = max(5, window.minutes)

        var suggestions: [Suggestion] = context.candidates().compactMap { candidate in
            let take = min(available, min(candidate.remainingMinutes, candidate.constraints.maxChunkMinutes))
            guard take >= 10 else { return nil }
            if take < candidate.constraints.minChunkMinutes && candidate.remainingMinutes > take { return nil }
            let chunk = TimeWindow(start: now, minutes: take)
            guard candidate.constraints.allows(window: chunk, calendar: clock.calendar) else { return nil }
            let score = scorer.score(candidate: candidate, window: chunk, state: state)

            var reasons = candidate.rationale + score.explanations
            if let risk = RiskEngine(clock: clock).assess(snapshot: snapshot, now: now).first(where: { $0.id == candidate.workItemID }),
               risk.level >= .high {
                reasons.insert("This is your highest-risk item today.", at: 0)
            }

            return Suggestion(
                title: candidate.title,
                subtitle: subtitle(for: candidate, snapshot: snapshot),
                estimatedMinutes: take,
                demand: candidate.demand,
                category: candidate.category,
                courseID: candidate.courseID,
                workItemID: candidate.workItemID,
                reviewItemIDs: candidate.reviewItemIDs,
                reasons: reasons.uniqued(),
                score: score.total
            )
        }

        suggestions.sort { $0.score > $1.score }

        // Always offer a rest option, and make it the top one when the human
        // is clearly running on empty.
        let depletion = snapshot.preferences.sleep.depletion(records: snapshot.sleepRecords, now: now, clock: clock)
        let restMinutes = min(available, depletion > 0.5 ? 45 : 25)
        let rest = Suggestion(
            title: depletion > 0.5 ? "Rest — properly" : "Take a break",
            subtitle: depletion > 0.5 ? "You're running a real sleep deficit" : "Protect the next session",
            estimatedMinutes: restMinutes,
            demand: .rest,
            category: .buffer,
            reasons: depletion > 0.5
                ? ["You've slept well below your target recently.", "Work done in this state mostly gets redone."]
                : ["Short breaks keep the rest of the day usable."],
            score: depletion > 0.5 ? (suggestions.first?.score ?? 0) + 0.5 : -1,
            isRest: true
        )

        if depletion > 0.5 {
            suggestions.insert(rest, at: 0)
        } else {
            suggestions.append(rest)
        }

        return Array(suggestions.prefix(5))
    }

    private func subtitle(for candidate: Candidate, snapshot: AppSnapshot) -> String {
        var parts: [String] = []
        if let course = snapshot.course(candidate.courseID) { parts.append(course.shortName) }
        parts.append(candidate.demand.title)
        if candidate.progress > 0.05 { parts.append("\(Int(candidate.progress * 100))% done") }
        return parts.joined(separator: " · ")
    }

    private func headline(
        current: ScheduleBlock?,
        freeWindow: TimeWindow?,
        nextFixed: ScheduledEvent?,
        now: Date,
        mode: DayMode
    ) -> String {
        if let current {
            let left = Int(current.window.end.timeIntervalSince(now) / 60)
            return "\(current.title) — \(Format.minutes(max(0, left))) left"
        }
        if let freeWindow, freeWindow.minutes >= 10 {
            if let nextFixed {
                return "You're free for \(Format.minutes(freeWindow.minutes)) until \(nextFixed.title)"
            }
            return "You're free for \(Format.minutes(freeWindow.minutes))"
        }
        if let nextFixed {
            let mins = Int(nextFixed.window.start.timeIntervalSince(now) / 60)
            return "\(nextFixed.title) starts in \(Format.minutes(max(0, mins)))"
        }
        return mode.blurb
    }
}
