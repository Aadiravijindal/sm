import Foundation

/// Turns a snapshot plus "what has happened so far" into a fresh plan, and
/// explains what changed.
///
/// This is the function the whole product is built around. It is called on
/// launch, on every completed or missed block, on every new commitment, and any
/// time the user says something that changes reality.
struct Replanner {
    let clock: AppClock

    struct Outcome {
        var plans: [DayPlan]
        var mode: DayMode
        var modeReasons: [String]
        var diagnostics: [String]

        var today: DayPlan? { plans.first }
    }

    /// Replans from `now` to the end of `horizonDays`, preserving history.
    func replan(
        snapshot: AppSnapshot,
        now: Date,
        horizonDays: Int = 7,
        forcedMode: DayMode? = nil
    ) -> Outcome {
        let horizonEnd = clock.endOfDay(clock.adding(days: max(0, horizonDays - 1), to: now))
        let horizon = TimeWindow(start: now, end: horizonEnd)
        let context = PlanningContext(snapshot: snapshot, clock: clock, now: now, horizon: horizon, mode: forcedMode)
        let result = SchedulerEngine(context: context).solve()

        var plans: [DayPlan] = []
        for day in context.daysInHorizon() {
            let dayWindow = clock.day(day)
            var blocks = result.blocks.filter { $0.window.overlaps(dayWindow) }

            // Carry forward what already happened today so the plan is a full
            // record of the day, not just its remaining hours.
            if let existing = snapshot.plan(for: day, clock: clock) {
                let settled = existing.blocks.filter { block in
                    block.outcome != .planned || block.window.end <= now || block.isLocked
                }
                blocks = (settled + blocks)
                    .uniquedByID()
                    .sorted { $0.window.start < $1.window.start }
            }

            let sleepWindow = snapshot.preferences.sleep.protectedWindow(
                after: day, clock: clock, extraMinutes: context.weights.extraSleepMinutes
            )

            var plan = DayPlan(
                date: clock.startOfDay(day),
                blocks: blocks,
                mode: context.mode,
                generatedAt: now,
                deferred: result.deferred.filter { deferred in
                    guard let suggested = deferred.suggestedDate else { return clock.isSameDay(day, now) }
                    return clock.isSameDay(suggested, day) || clock.isSameDay(day, now)
                },
                sleepWindow: sleepWindow,
                projectedSleepMinutes: sleepWindow.minutes
            )
            plan.changes = diff(previous: snapshot.plan(for: day, clock: clock), next: plan, now: now)
            plan.summary = summarise(plan: plan, context: context)
            plans.append(plan)
        }

        return Outcome(
            plans: plans,
            mode: context.mode,
            modeReasons: context.modeReasons,
            diagnostics: result.diagnostics
        )
    }

    // MARK: - Diffing

    func diff(previous: DayPlan?, next: DayPlan, now: Date) -> [DayPlan.PlanChange] {
        guard let previous else {
            return next.blocks
                .filter { $0.window.end > now }
                .map { .init(kind: .added, title: $0.title, detail: "Scheduled \(Format.range($0.window, calendar: clock.calendar))") }
        }

        var changes: [DayPlan.PlanChange] = []
        let previousBySubject = Dictionary(grouping: previous.blocks) { $0.subject }
        let nextBySubject = Dictionary(grouping: next.blocks) { $0.subject }

        for (subject, oldBlocks) in previousBySubject {
            let oldMinutes = oldBlocks.reduce(0) { $0 + $1.minutes }
            let title = oldBlocks.first?.title ?? "Something"
            guard let newBlocks = nextBySubject[subject] else {
                if oldBlocks.contains(where: { $0.outcome == .planned && $0.window.end > now }) {
                    changes.append(.init(kind: .removed, title: title, detail: "Dropped from today"))
                }
                continue
            }
            let newMinutes = newBlocks.reduce(0) { $0 + $1.minutes }
            let oldStart = oldBlocks.map(\.window.start).min()
            let newStart = newBlocks.map(\.window.start).min()

            if let o = oldStart, let n = newStart, abs(o.timeIntervalSince(n)) > 300 {
                changes.append(.init(
                    kind: .moved,
                    title: title,
                    detail: "Moved from \(Format.clock(o, calendar: clock.calendar)) to \(Format.clock(n, calendar: clock.calendar))"
                ))
            } else if newMinutes < oldMinutes - 5 {
                changes.append(.init(kind: .shortened, title: title, detail: "Shortened to \(Format.minutes(newMinutes))"))
            } else if newMinutes > oldMinutes + 5 {
                changes.append(.init(kind: .lengthened, title: title, detail: "Extended to \(Format.minutes(newMinutes))"))
            }
        }

        for (subject, newBlocks) in nextBySubject where previousBySubject[subject] == nil {
            guard let first = newBlocks.first, first.category != .buffer else { continue }
            changes.append(.init(
                kind: .added,
                title: first.title,
                detail: "Added at \(Format.clock(first.window.start, calendar: clock.calendar))"
            ))
        }

        return changes
    }

    // MARK: - Narration

    private func summarise(plan: DayPlan, context: PlanningContext) -> String {
        let work = plan.blocks.filter { $0.category.isAcademic }
        let total = work.reduce(0) { $0 + $1.minutes }
        guard total > 0 else {
            return "Nothing academic scheduled — \(context.mode.blurb.lowercased())"
        }
        let courses = Set(work.compactMap { $0.courseID })
            .compactMap { context.snapshot.course($0)?.shortName }
            .sorted()
        var parts = ["\(Format.minutes(total)) of work"]
        if !courses.isEmpty {
            parts.append("across \(courses.prefix(3).joined(separator: ", "))")
        }
        let deep = work.filter { $0.demand == .deep }.reduce(0) { $0 + $1.minutes }
        if deep > 0 {
            parts.append("including \(Format.minutes(deep)) of deep work")
        }
        return parts.joined(separator: " ") + "."
    }
}

extension Array where Element == ScheduleBlock {
    func uniquedByID() -> [ScheduleBlock] {
        var seen = Set<UUID>()
        var out: [ScheduleBlock] = []
        for block in self where seen.insert(block.id).inserted {
            // Never keep two blocks that occupy the same time for the same thing.
            if out.contains(where: { $0.subject == block.subject && $0.window.overlaps(block.window) }) { continue }
            out.append(block)
        }
        return out
    }
}
