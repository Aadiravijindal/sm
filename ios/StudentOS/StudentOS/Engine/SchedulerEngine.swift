import Foundation

/// The solver.
///
/// Two passes, then a repair pass:
///
/// 1. **Commitment pass** — anything with a real deadline inside the horizon gets
///    its required minutes reserved first, earliest-deadline-first, choosing the
///    best-scoring feasible windows before that deadline. This is what stops the
///    app from cheerfully filling your morning with gym while a submission burns.
/// 2. **Opportunity pass** — remaining free time is filled with whatever scores
///    best right there: reviews, long-horizon work, rest.
/// 3. **Repair pass** — merges adjacent slivers of the same item, inserts breaks,
///    and drops anything that ended up below the "worth doing" bar.
struct SchedulerEngine {
    let context: PlanningContext

    struct Result {
        var blocks: [ScheduleBlock]
        var deferred: [DayPlan.DeferredItem]
        var diagnostics: [String]
    }

    func solve() -> Result {
        var state = ScoringModel.PlacementState()
        let scorer = ScoringModel(context: context)
        var free = context.freeWindows()
        var placements: [Placement] = []
        var diagnostics: [String] = []

        let allCandidates = context.candidates()
        guard !allCandidates.isEmpty else {
            return Result(blocks: [], deferred: [], diagnostics: ["Nothing to schedule."])
        }

        // ---------- Pass 1: deadline-bound commitments ----------
        let committed = allCandidates
            .filter { $0.deadline != nil && $0.deadline! <= context.horizon.end }
            .sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }

        for candidate in committed {
            let needed = candidate.remainingMinutes
            let placed = allocate(
                candidate: candidate,
                minutes: needed,
                into: &free,
                state: &state,
                scorer: scorer,
                placements: &placements,
                requireBeforeDeadline: true
            )
            if placed < needed {
                diagnostics.append("Could only fit \(Format.minutes(placed)) of \(Format.minutes(needed)) for \(candidate.title) before its deadline.")
            }
        }

        // ---------- Pass 2: opportunistic fill ----------
        let opportunistic = allCandidates.filter { candidate in
            let alreadyPlaced = state.assigned[candidate.id] ?? 0
            return alreadyPlaced < candidate.remainingMinutes
        }

        var guardCount = 0
        while !free.isEmpty && guardCount < 500 {
            guardCount += 1
            guard let choice = bestNextPlacement(
                windows: free, candidates: opportunistic, state: state, scorer: scorer
            ) else { break }
            guard choice.score.total > 0.15 else { break }
            commit(
                candidate: choice.candidate,
                window: choice.chunk,
                score: choice.score,
                into: &free,
                state: &state,
                placements: &placements,
                sourceWindow: choice.window
            )
        }

        // ---------- Pass 3: repair ----------
        var blocks = placements
            .sorted { $0.window.start < $1.window.start }
            .map { $0.asBlock(context: context) }
        blocks = merge(blocks: blocks)
        blocks = insertBreaks(into: blocks)

        // ---------- Deferred ----------
        var deferred: [DayPlan.DeferredItem] = []
        for candidate in allCandidates {
            let placed = state.assigned[candidate.id] ?? 0
            guard placed < candidate.remainingMinutes else { continue }
            let missing = candidate.remainingMinutes - placed
            guard missing >= 10 else { continue }
            let reason: String
            if let deadline = candidate.deadline, deadline <= context.horizon.end {
                reason = "\(Format.minutes(missing)) still unplaced before the deadline."
            } else if placed == 0 {
                reason = "Nothing urgent enough to claim time today."
            } else {
                reason = "\(Format.minutes(missing)) left for another day."
            }
            deferred.append(DayPlan.DeferredItem(
                workItemID: candidate.workItemID,
                title: candidate.title,
                reason: reason,
                suggestedDate: candidate.deadline.map { context.clock.adding(days: -1, to: $0) }
            ))
        }

        return Result(blocks: blocks, deferred: deferred, diagnostics: diagnostics)
    }

    // MARK: - Placement

    private struct Placement {
        var candidate: Candidate
        var window: TimeWindow
        var score: ScoringModel.Score

        func asBlock(context: PlanningContext) -> ScheduleBlock {
            let subject: ScheduleBlock.Subject
            switch candidate.kind {
            case .work(let id): subject = .work(id)
            case .review(let ids): subject = .review(ids)
            case .selfCare: subject = .freeChoice
            }
            var rationale = candidate.rationale
            rationale.append(contentsOf: score.explanations)
            return ScheduleBlock(
                window: window,
                subject: subject,
                title: candidate.title,
                category: candidate.category,
                demand: candidate.demand,
                flexibility: candidate.constraints.flexibility,
                importance: candidate.importance,
                courseID: candidate.courseID,
                rationale: rationale.uniqued(),
                score: score.total
            )
        }
    }

    /// Reserves up to `minutes` for one candidate, best windows first.
    private func allocate(
        candidate: Candidate,
        minutes: Int,
        into free: inout [TimeWindow],
        state: inout ScoringModel.PlacementState,
        scorer: ScoringModel,
        placements: inout [Placement],
        requireBeforeDeadline: Bool
    ) -> Int {
        var remaining = minutes
        var guardCount = 0
        while remaining >= max(10, candidate.constraints.minChunkMinutes) && guardCount < 200 {
            guardCount += 1
            var best: (index: Int, chunk: TimeWindow, score: ScoringModel.Score)?
            for (index, window) in free.enumerated() {
                if requireBeforeDeadline, let deadline = candidate.deadline, window.start >= deadline { continue }
                guard let chunk = chunkFor(candidate: candidate, in: window, remaining: remaining) else { continue }
                let score = scorer.score(candidate: candidate, window: chunk, state: state)
                if best == nil || score.total > best!.score.total {
                    best = (index, chunk, score)
                }
            }
            guard let choice = best, choice.score.total > -2.5 else { break }
            let sourceWindow = free[choice.index]
            commit(
                candidate: candidate,
                window: choice.chunk,
                score: choice.score,
                into: &free,
                state: &state,
                placements: &placements,
                sourceWindow: sourceWindow
            )
            remaining -= choice.chunk.minutes
            if !candidate.constraints.splittable { break }
        }
        return minutes - max(0, remaining)
    }

    /// Picks the single best (window, candidate) pair available right now.
    private struct Choice {
        var window: TimeWindow
        var candidate: Candidate
        var chunk: TimeWindow
        var score: ScoringModel.Score
    }

    private func bestNextPlacement(
        windows: [TimeWindow],
        candidates: [Candidate],
        state: ScoringModel.PlacementState,
        scorer: ScoringModel
    ) -> Choice? {
        var best: Choice?
        for window in windows {
            for candidate in candidates {
                let placed = state.assigned[candidate.id] ?? 0
                let remaining = candidate.remainingMinutes - placed
                guard remaining >= 10 else { continue }
                guard let chunk = chunkFor(candidate: candidate, in: window, remaining: remaining) else { continue }
                let score = scorer.score(candidate: candidate, window: chunk, state: state)
                if best == nil || score.total > best!.score.total {
                    best = Choice(window: window, candidate: candidate, chunk: chunk, score: score)
                }
            }
        }
        return best
    }

    /// The slice of `window` this candidate would take, respecting chunk sizes,
    /// constraint windows and dependencies.
    private func chunkFor(candidate: Candidate, in window: TimeWindow, remaining: Int) -> TimeWindow? {
        guard dependenciesSatisfied(for: candidate, startingAt: window.start) else { return nil }

        var start = window.start
        if let earliest = candidate.constraints.earliestStart, earliest > start { start = earliest }
        if start < context.now { start = context.now }
        // Round up to the next 5-minute boundary so blocks look human.
        let minute = context.clock.minutesSinceMidnight(start)
        let rounded = ((minute + 4) / 5) * 5
        if rounded != minute {
            start = context.clock.date(onDayOf: start, minutesSinceMidnight: rounded)
        }
        guard start < window.end else { return nil }

        var end = window.end
        if let latest = candidate.constraints.latestEnd, latest < end { end = latest }
        if let deadline = candidate.deadline, deadline < end { end = deadline }
        guard end > start else { return nil }

        let available = Int(end.timeIntervalSince(start) / 60)
        let maxChunk = min(candidate.constraints.maxChunkMinutes, context.weights.maxChunkCeiling)
        let take = min(remaining, min(available, candidate.constraints.splittable ? maxChunk : remaining))
        guard take >= min(candidate.constraints.minChunkMinutes, remaining) else { return nil }
        guard take >= 10 else { return nil }

        let chunk = TimeWindow(start: start, minutes: take)
        guard candidate.constraints.allows(window: chunk, calendar: context.calendar) else { return nil }
        return chunk
    }

    private func dependenciesSatisfied(for candidate: Candidate, startingAt date: Date) -> Bool {
        let deps = candidate.constraints.dependsOn
        guard !deps.isEmpty else { return true }
        for dep in deps {
            guard let item = context.snapshot.workItem(dep) else { continue }
            if item.status == .done || item.status == .dropped { continue }
            return false
        }
        return true
    }

    private func commit(
        candidate: Candidate,
        window: TimeWindow,
        score: ScoringModel.Score,
        into free: inout [TimeWindow],
        state: inout ScoringModel.PlacementState,
        placements: inout [Placement],
        sourceWindow: TimeWindow
    ) {
        placements.append(Placement(candidate: candidate, window: window, score: score))

        // Reserve the block plus any required buffer after it.
        let buffer = candidate.constraints.bufferAfterMinutes
        let reserved = TimeWindow(start: window.start, end: window.end.addingTimeInterval(TimeInterval(buffer) * 60))
        free = free.flatMap { $0.subtracting(reserved) }.filter { $0.minutes >= 10 }.sorted { $0.start < $1.start }

        state.assigned[candidate.id, default: 0] += window.minutes
        let day = context.clock.startOfDay(window.start)
        state.demandMinutesPerDay[day, default: [:]][candidate.demand, default: 0] += window.minutes
        if candidate.category.isAcademic {
            state.totalWorkMinutesPerDay[day, default: 0] += window.minutes
        }
        state.fatiguePerDay[day, default: 0] += candidate.demand.drainPerHour * Double(window.minutes) / 60.0
        state.lastPlacement = (candidate, window)
        _ = sourceWindow
    }

    // MARK: - Repair

    /// Adjacent blocks for the same item become one longer session.
    private func merge(blocks: [ScheduleBlock]) -> [ScheduleBlock] {
        var out: [ScheduleBlock] = []
        for block in blocks.sorted(by: { $0.window.start < $1.window.start }) {
            if var last = out.last,
               last.subject == block.subject,
               abs(block.window.start.timeIntervalSince(last.window.end)) < 60,
               last.window.minutes + block.window.minutes <= context.weights.maxChunkCeiling + 30 {
                last.window = TimeWindow(start: last.window.start, end: block.window.end)
                last.rationale = (last.rationale + block.rationale).uniqued()
                last.score = max(last.score, block.score)
                out[out.count - 1] = last
            } else {
                out.append(block)
            }
        }
        return out
    }

    /// Inserts short breaks between long back-to-back demanding sessions.
    private func insertBreaks(into blocks: [ScheduleBlock]) -> [ScheduleBlock] {
        let breakMinutes = context.preferences.study.breakMinutes
        guard breakMinutes > 0 else { return blocks }
        var out: [ScheduleBlock] = []
        for block in blocks {
            if let last = out.last,
               last.window.end == block.window.start,
               last.demand.focusSensitivity > 0.5,
               block.demand.focusSensitivity > 0.5,
               last.minutes >= 45 {
                var shortened = block
                let newStart = block.window.start.addingTimeInterval(TimeInterval(breakMinutes) * 60)
                if newStart < block.window.end.addingTimeInterval(-600) {
                    shortened.window = TimeWindow(start: newStart, end: block.window.end)
                    out.append(ScheduleBlock(
                        window: TimeWindow(start: block.window.start, minutes: breakMinutes),
                        subject: .buffer,
                        title: "Break",
                        category: .buffer,
                        demand: .rest,
                        flexibility: .flexible,
                        importance: .low,
                        rationale: ["You've been at it for \(Format.minutes(last.minutes)) straight."]
                    ))
                    out.append(shortened)
                    continue
                }
            }
            out.append(block)
        }
        return out
    }
}
