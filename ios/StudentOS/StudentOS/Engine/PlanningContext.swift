import Foundation

/// A single thing the scheduler may place into time.
///
/// Candidates are derived, never stored: work items, due reviews and
/// auto-generated revision all collapse into this one shape so the solver has
/// exactly one kind of thing to reason about.
struct Candidate: Identifiable, Hashable {
    enum Kind: Hashable {
        case work(UUID)
        case review([UUID])
        case selfCare(EventCategory)
    }

    var id: UUID = UUID()
    var kind: Kind
    var title: String
    var category: EventCategory
    var constraints: ConstraintSet
    /// Effort still required, already corrected for the user's estimation bias.
    var remainingMinutes: Int
    var courseID: UUID?
    var progress: Double = 0
    /// Reasons this candidate is being considered at all.
    var rationale: [String] = []

    var deadline: Date? { constraints.deadline }
    var demand: EnergyDemand { constraints.demand }
    var importance: Importance { constraints.importance }

    var workItemID: UUID? {
        if case let .work(id) = kind { return id }
        return nil
    }

    var reviewItemIDs: [UUID] {
        if case let .review(ids) = kind { return ids }
        return []
    }
}

/// Everything the planner needs, resolved once, up front.
struct PlanningContext {
    var snapshot: AppSnapshot
    var clock: AppClock
    var now: Date
    var horizon: TimeWindow
    var mode: DayMode
    var weights: StrategyWeights
    var modeReasons: [String]

    var preferences: Preferences { snapshot.preferences }
    var calendar: Calendar { clock.calendar }
    var energy: EnergyProfile { snapshot.energyProfile }

    init(snapshot: AppSnapshot, clock: AppClock, now: Date, horizon: TimeWindow, mode: DayMode? = nil) {
        self.snapshot = snapshot
        self.clock = clock
        self.now = now
        self.horizon = horizon
        if let mode {
            self.mode = mode
            self.modeReasons = []
        } else {
            let detection = ModeDetector(clock: clock).detect(snapshot: snapshot, now: now)
            self.mode = detection.mode
            self.modeReasons = detection.reasons
        }
        self.weights = StrategyWeights.forMode(self.mode)
    }

    // MARK: - Occupancy

    /// The immovable footprint of the horizon: fixed events, protected sleep,
    /// meals, and travel padding.
    func occupiedWindows(includingSoft: Bool) -> [TimeWindow] {
        var busy: [TimeWindow] = []
        for event in snapshot.events where !event.isCancelled {
            guard event.occupiedWindow.overlaps(horizon) else { continue }
            switch event.constraints.flexibility {
            case .fixed:
                busy.append(event.occupiedWindow)
            case .soft:
                if includingSoft { busy.append(event.occupiedWindow) }
            case .flexible:
                if includingSoft { busy.append(event.occupiedWindow) }
            }
        }
        busy.append(contentsOf: sleepWindows())
        if preferences.study.protectMealTimes { busy.append(contentsOf: mealWindows()) }
        return busy.normalised()
    }

    func sleepWindows() -> [TimeWindow] {
        var out: [TimeWindow] = []
        let sleep = preferences.sleep
        for day in daysInHorizon() {
            let window = sleep.protectedWindow(after: day, clock: clock, extraMinutes: weights.extraSleepMinutes)
            if window.overlaps(horizon) { out.append(window) }
            // Also protect the tail of the night that ends on this day.
            let previous = sleep.protectedWindow(after: clock.adding(days: -1, to: day), clock: clock, extraMinutes: weights.extraSleepMinutes)
            if previous.overlaps(horizon) { out.append(previous) }
        }
        return out.normalised()
    }

    func mealWindows() -> [TimeWindow] {
        var out: [TimeWindow] = []
        let study = preferences.study
        for day in daysInHorizon() {
            for minute in [study.lunchMinute, study.dinnerMinute] {
                let start = clock.date(onDayOf: day, minutesSinceMidnight: minute)
                let w = TimeWindow(start: start, minutes: study.mealMinutes)
                if w.overlaps(horizon) { out.append(w) }
            }
        }
        return out
    }

    func daysInHorizon() -> [Date] {
        var days: [Date] = []
        var day = clock.startOfDay(horizon.start)
        var guardCount = 0
        while day < horizon.end && guardCount < 400 {
            days.append(day)
            day = clock.adding(days: 1, to: day)
            guardCount += 1
        }
        return days
    }

    /// The stretches of each day the user is willing to have planned at all.
    func plannableBounds() -> [TimeWindow] {
        let study = preferences.study
        var out: [TimeWindow] = []
        for day in daysInHorizon() {
            if study.protectedWeekdays.contains(clock.weekday(day)) { continue }
            let start = clock.date(onDayOf: day, minutesSinceMidnight: study.dayStartMinute)
            let end = clock.date(onDayOf: day, minutesSinceMidnight: min(1439, study.dayEndMinute))
            let window = TimeWindow(start: start, end: end)
            if let clamped = window.intersection(horizon) { out.append(clamped) }
        }
        return out.normalised()
    }

    /// Free windows available for flexible work, ordered chronologically.
    func freeWindows(includingSoftCommitments: Bool = true) -> [TimeWindow] {
        let bounds = plannableBounds()
        let busy = occupiedWindows(includingSoft: includingSoftCommitments)
        return bounds.subtracting(busy)
            .filter { $0.minutes >= 10 }
            .sorted { $0.start < $1.start }
    }

    // MARK: - Candidates

    func candidates() -> [Candidate] {
        var out: [Candidate] = []
        out.append(contentsOf: workCandidates())
        out.append(contentsOf: reviewCandidates())
        return out
    }

    func workCandidates() -> [Candidate] {
        snapshot.workItems.compactMap { item -> Candidate? in
            guard item.isOpen else { return nil }
            let remaining = snapshot.estimation.corrected(minutes: item.rawRemainingMinutes, category: item.category)
            guard remaining > 0 else { return nil }
            if !item.constraints.requiresModes.isEmpty && !item.constraints.requiresModes.contains(mode) { return nil }

            var rationale: [String] = []
            if let deadline = item.deadline {
                let days = clock.daysBetween(now, deadline)
                if days <= 0 { rationale.append("Due today") }
                else if days == 1 { rationale.append("Due tomorrow") }
                else { rationale.append("Due in \(days) days") }
            }
            if item.progress > 0.05 {
                rationale.append("\(Int(item.progress * 100))% complete")
            }
            if item.constraints.importance >= .high {
                rationale.append("\(item.constraints.importance.title) priority")
            }
            if let course = snapshot.course(item.courseID) {
                rationale.append(course.shortName)
            }
            if remaining != item.rawRemainingMinutes {
                rationale.append("Estimate adjusted to \(Format.minutes(remaining)) from your history")
            }

            var constraints = item.constraints
            constraints.maxChunkMinutes = min(constraints.maxChunkMinutes, weights.maxChunkCeiling)
            if let pinned = item.pinnedStart {
                constraints.earliestStart = pinned
                constraints.flexibility = .fixed
            }

            return Candidate(
                kind: .work(item.id),
                title: item.title,
                category: item.category,
                constraints: constraints,
                remainingMinutes: remaining,
                courseID: item.courseID,
                progress: item.progress,
                rationale: rationale
            )
        }
    }

    /// Due spaced-repetition items, bundled per course into sittings the user
    /// would actually recognise as "revise databases for 20 minutes".
    func reviewCandidates() -> [Candidate] {
        guard preferences.study.autoScheduleRevision else { return [] }
        let due = snapshot.reviewItems.filter { $0.isDue(now: horizon.end) && !$0.isSuspended }
        guard !due.isEmpty else { return [] }

        let grouped = Dictionary(grouping: due) { $0.courseID }
        return grouped.compactMap { courseID, items -> Candidate? in
            let sorted = items.sorted { $0.overdueDays(now: now) > $1.overdueDays(now: now) }
            let minutes = min(60, max(10, sorted.reduce(0) { $0 + $1.estimatedMinutes }))
            let course = snapshot.course(courseID)
            var constraints = ConstraintSet()
            constraints.demand = .light
            constraints.importance = course?.priority ?? .normal
            constraints.minChunkMinutes = 10
            constraints.maxChunkMinutes = min(40, weights.maxChunkCeiling)
            constraints.splittable = true
            // Reviews decay in value: give them a soft deadline of tomorrow night.
            constraints.deadline = clock.endOfDay(clock.adding(days: 1, to: now))

            let overdue = sorted.filter { $0.isDue(now: now) }.count
            var rationale = ["\(sorted.count) topic\(sorted.count == 1 ? "" : "s") scheduled for review"]
            if overdue > 0 { rationale.append("\(overdue) already due") }
            if let exam = snapshot.exams.filter({ $0.courseID == courseID && $0.date > now }).min(by: { $0.date < $1.date }) {
                rationale.append("\(exam.title) in \(clock.daysBetween(now, exam.date)) days")
                constraints.importance = .high
            }

            return Candidate(
                kind: .review(sorted.map(\.id)),
                title: course.map { "Review · \($0.shortName)" } ?? "Review",
                category: .revision,
                constraints: constraints,
                remainingMinutes: minutes,
                courseID: courseID,
                rationale: rationale
            )
        }
        .sorted { ($0.constraints.importance.rawValue) > ($1.constraints.importance.rawValue) }
    }

    // MARK: - Budgets

    var deepWorkBudgetMinutes: Int {
        Int(Double(preferences.study.maxDeepWorkMinutesPerDay) * weights.deepWorkBudgetMultiplier)
    }

    var totalWorkBudgetMinutes: Int {
        Int(Double(preferences.study.maxTotalWorkMinutesPerDay) * weights.totalWorkBudgetMultiplier)
    }
}
