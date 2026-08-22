import Foundation

/// Scores "how good is it to do *this* in *that* window".
///
/// Every term is bounded and named, because the app has to be able to explain
/// its own decisions to a stressed student at 2am.
struct ScoringModel {
    let context: PlanningContext

    struct Score {
        var total: Double
        var components: [String: Double]
        var explanations: [String]
    }

    struct PlacementState {
        /// Minutes already assigned to each candidate in this planning pass.
        var assigned: [UUID: Int] = [:]
        /// Minutes of each demand class assigned per day.
        var demandMinutesPerDay: [Date: [EnergyDemand: Int]] = [:]
        var totalWorkMinutesPerDay: [Date: Int] = [:]
        /// The last block placed, for continuity and travel reasoning.
        var lastPlacement: (candidate: Candidate, window: TimeWindow)?
        /// Accumulated fatigue in "focus units" per day.
        var fatiguePerDay: [Date: Double] = [:]
    }

    func score(candidate: Candidate, window: TimeWindow, state: PlacementState) -> Score {
        let w = context.weights
        var components: [String: Double] = [:]
        var explanations: [String] = []

        // --- Urgency: how close is the deadline relative to the work left?
        let urgency = urgencyTerm(candidate: candidate, window: window, state: state)
        components["urgency"] = urgency * w.urgency
        if urgency > 0.75 { explanations.append("There isn't much room left before the deadline.") }

        // --- Importance
        let importance = candidate.importance.weight / Importance.critical.weight
        components["importance"] = importance * w.importance
        if candidate.importance >= .high { explanations.append("You marked this \(candidate.importance.title.lowercased()) priority.") }

        // --- Energy fit
        let focus = context.energy.focus(over: window, calendar: context.calendar)
        let fatigue = state.fatiguePerDay[context.clock.startOfDay(window.start)] ?? 0
        let effectiveFocus = max(0, focus - fatigue * 0.06)
        let sensitivity = candidate.demand.focusSensitivity
        let energyFit = effectiveFocus * sensitivity + (1 - sensitivity) * 0.65
        components["energy"] = energyFit * w.energyFit
        if sensitivity > 0.7 && effectiveFocus > 0.75 {
            explanations.append("This is one of your sharpest stretches of the day.")
        } else if sensitivity > 0.7 && effectiveFocus < 0.4 {
            explanations.append("Low-focus window — not ideal for this, but the deadline wins.")
        }

        // --- Preferred time of day
        var preference = 0.0
        if let preferred = candidate.constraints.preferredStartMinute {
            let actual = context.clock.minutesSinceMidnight(window.start)
            let delta = Double(abs(actual - preferred))
            preference = max(0, 1 - delta / 240.0)
            if preference > 0.8 { explanations.append("This is when you normally do it.") }
        }
        components["preference"] = preference * w.preference

        // --- Continuity: staying on one course beats thrashing between three.
        var continuity = 0.0
        if let last = state.lastPlacement {
            let adjacent = abs(last.window.end.timeIntervalSince(window.start)) < 45 * 60
            if adjacent {
                if last.candidate.courseID != nil && last.candidate.courseID == candidate.courseID { continuity += 0.7 }
                if last.candidate.id == candidate.id { continuity += 0.5 }
                if last.candidate.demand == candidate.demand { continuity += 0.2 }
            }
        }
        components["continuity"] = min(1, continuity) * w.continuity

        // --- Academic / leisure bias from the mode
        if candidate.category.isAcademic {
            components["modeBias"] = (w.academicBias - 1) * 0.5
        } else if candidate.category == .leisure || candidate.category == .social {
            components["modeBias"] = (w.leisureBias - 1) * 0.5
        }

        // --- Fragmentation penalty
        let chunk = window.minutes
        var fragmentation = 0.0
        if chunk < candidate.constraints.minChunkMinutes {
            fragmentation = -1.5
            explanations.append("Too short a slot to be worth starting.")
        } else if candidate.demand == .deep && chunk < 40 {
            fragmentation = -0.35
        }
        components["fragmentation"] = fragmentation

        // --- Diminishing returns within a day
        let alreadyToday = state.assigned[candidate.id] ?? 0
        if alreadyToday > 0 {
            let ratio = Double(alreadyToday) / Double(max(30, candidate.remainingMinutes))
            components["saturation"] = -min(1.2, ratio * 0.8)
        }

        // --- Budget pressure: pushing past the day's limits gets expensive fast.
        let day = context.clock.startOfDay(window.start)
        let totalToday = state.totalWorkMinutesPerDay[day] ?? 0
        if candidate.category.isAcademic {
            let over = Double(totalToday + chunk - context.totalWorkBudgetMinutes)
            if over > 0 {
                components["overwork"] = -min(3.0, over / 60.0) * w.wellbeing
                explanations.append("You'd be past your daily work limit here.")
            }
            if candidate.demand == .deep {
                let deepToday = state.demandMinutesPerDay[day]?[.deep] ?? 0
                let deepOver = Double(deepToday + chunk - context.deepWorkBudgetMinutes)
                if deepOver > 0 {
                    components["deepOverload"] = -min(2.5, deepOver / 45.0) * w.wellbeing
                }
            }
        }

        // --- Travel
        if let travel = travelPenalty(candidate: candidate, window: window, state: state) {
            components["travel"] = -travel
            if travel > 0.4 { explanations.append("You'd have to move locations for this.") }
        }

        // --- Lateness: scheduling past the deadline is nearly always wrong.
        if let deadline = candidate.deadline, window.end > deadline {
            components["late"] = -6
        }

        let total = components.values.reduce(0, +)
        return Score(total: total, components: components, explanations: explanations)
    }

    /// 0...1, saturating as slack disappears.
    private func urgencyTerm(candidate: Candidate, window: TimeWindow, state: PlacementState) -> Double {
        guard let deadline = candidate.deadline else { return 0.12 }
        let remaining = max(0, candidate.remainingMinutes - (state.assigned[candidate.id] ?? 0))
        guard remaining > 0 else { return 0 }
        let minutesUntilDeadline = max(1.0, deadline.timeIntervalSince(window.start) / 60.0)
        // Slack ratio: how much of the remaining calendar time this work needs.
        let pressure = Double(remaining) / minutesUntilDeadline
        if pressure >= 1 { return 1 }
        return min(1, pow(pressure, 0.6))
    }

    private func travelPenalty(candidate: Candidate, window: TimeWindow, state: PlacementState) -> Double? {
        guard let location = candidate.constraints.location else { return nil }
        guard let last = state.lastPlacement else { return nil }
        let previousLocation = last.candidate.constraints.location
        guard previousLocation != location else { return 0 }
        let gapMinutes = window.start.timeIntervalSince(last.window.end) / 60
        let needed = Double(context.preferences.study.commuteMinutesToCampus)
        guard gapMinutes < needed else { return 0.1 }
        return min(1.5, (needed - gapMinutes) / max(1, needed))
    }
}
