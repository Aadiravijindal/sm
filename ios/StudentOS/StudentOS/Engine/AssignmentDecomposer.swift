import Foundation

/// Turns "CS project, due September 4" into a real plan of stages with their
/// own estimates, dependencies and internal deadlines.
///
/// A shortfall in one stage reflows every stage after it, because they are
/// ordinary `WorkItem`s with dependencies — not a special case.
struct AssignmentDecomposer {
    let clock: AppClock

    /// Heuristic templates keyed on the words students actually use.
    static func template(for title: String, details: String, totalMinutes: Int) -> WorkBreakdown {
        let text = (title + " " + details).lowercased()

        func stages(_ spec: [(String, Double, EnergyDemand)]) -> WorkBreakdown {
            var accumulated = 0.0
            let total = spec.reduce(0.0) { $0 + $1.1 }
            let stages = spec.map { item -> WorkBreakdown.Stage in
                accumulated += item.1
                return WorkBreakdown.Stage(
                    title: item.0,
                    minutes: max(15, Int((Double(totalMinutes) * item.1 / total).rounded())),
                    demand: item.2,
                    dueFraction: accumulated / total
                )
            }
            return WorkBreakdown(stages: stages)
        }

        if text.contains("essay") || text.contains("report") || text.contains("dissertation") || text.contains("write") {
            return stages([
                ("Read the brief and mark the criteria", 0.05, .admin),
                ("Research and gather sources", 0.2, .medium),
                ("Outline the argument", 0.1, .creative),
                ("Write the first draft", 0.35, .deep),
                ("Revise and tighten", 0.18, .deep),
                ("Reference and format", 0.07, .admin),
                ("Final read-through", 0.05, .light)
            ])
        }

        if text.contains("project") || text.contains("code") || text.contains("program") || text.contains("app") || text.contains("implement") {
            return stages([
                ("Understand the requirements", 0.06, .medium),
                ("Research and pick an approach", 0.12, .medium),
                ("Design the architecture", 0.1, .creative),
                ("Implement the core", 0.38, .deep),
                ("Test and debug", 0.16, .deep),
                ("Documentation", 0.12, .admin),
                ("Final review and submit", 0.06, .light)
            ])
        }

        if text.contains("problem set") || text.contains("exercises") || text.contains("worksheet") || text.contains("questions") {
            return stages([
                ("Review the relevant lecture material", 0.18, .medium),
                ("First pass — the ones you can do", 0.32, .medium),
                ("Second pass — the hard ones", 0.35, .deep),
                ("Check and write up", 0.15, .light)
            ])
        }

        if text.contains("presentation") || text.contains("slides") || text.contains("talk") {
            return stages([
                ("Decide the message", 0.12, .creative),
                ("Gather content", 0.22, .medium),
                ("Build the slides", 0.34, .creative),
                ("Write the script", 0.16, .medium),
                ("Rehearse", 0.16, .light)
            ])
        }

        if text.contains("lab") || text.contains("experiment") {
            return stages([
                ("Pre-lab reading", 0.15, .medium),
                ("Data analysis", 0.35, .deep),
                ("Write up results", 0.35, .deep),
                ("Check and submit", 0.15, .admin)
            ])
        }

        if text.contains("revise") || text.contains("revision") || text.contains("exam") || text.contains("study for") {
            return stages([
                ("Map what's examinable", 0.1, .admin),
                ("Work through the weak topics", 0.4, .deep),
                ("Past papers", 0.3, .deep),
                ("Active recall pass", 0.2, .medium)
            ])
        }

        return stages([
            ("Understand what's required", 0.12, .medium),
            ("Main work", 0.58, .deep),
            ("Review and polish", 0.2, .medium),
            ("Submit", 0.1, .admin)
        ])
    }

    /// Produces the `WorkItem` stages for an assignment.
    func decompose(
        assignment: Assignment,
        estimationModel: EstimationModel,
        now: Date,
        breakdown: WorkBreakdown? = nil
    ) -> [WorkItem] {
        let total = estimationModel.corrected(minutes: assignment.estimatedMinutes, category: .assignmentWork)
        let plan = breakdown ?? Self.template(for: assignment.title, details: assignment.details, totalMinutes: total)

        // Runway = from now until the deadline, minus a safety margin so the
        // final stage never lands in the last hour before submission.
        let runway = max(3600, assignment.dueDate.timeIntervalSince(now))
        let safeEnd = assignment.dueDate.addingTimeInterval(-min(runway * 0.1, 12 * 3600))

        var items: [WorkItem] = []
        var previousID: UUID?

        for (index, stage) in plan.stages.enumerated() {
            var constraints = ConstraintSet()
            constraints.flexibility = .flexible
            constraints.importance = assignment.importance
            constraints.demand = stage.demand
            constraints.minChunkMinutes = stage.demand == .deep ? 40 : 20
            constraints.maxChunkMinutes = stage.demand == .deep ? 90 : 60
            constraints.deadline = now.addingTimeInterval(
                safeEnd.timeIntervalSince(now) * stage.dueFraction
            )
            if stage.dependsOnPrevious, let previousID {
                constraints.dependsOn = [previousID]
            }

            let item = WorkItem(
                title: "\(assignment.title) — \(stage.title)",
                details: index == 0 ? assignment.details : "",
                category: .assignmentWork,
                constraints: constraints,
                estimatedMinutes: stage.minutes,
                courseID: assignment.courseID,
                assignmentID: assignment.id,
                parentID: nil,
                stageIndex: index,
                createdAt: now,
                updatedAt: now
            )
            previousID = item.id
            items.append(item)
        }

        return items
    }

    /// When one stage overruns, later stages' internal deadlines are pushed —
    /// but never past the real submission deadline.
    func reflow(stages: [WorkItem], assignment: Assignment, now: Date) -> [WorkItem] {
        let open = stages.filter { $0.isOpen }.sorted { ($0.stageIndex ?? 0) < ($1.stageIndex ?? 0) }
        guard !open.isEmpty else { return stages }

        let totalRemaining = open.reduce(0) { $0 + $1.rawRemainingMinutes }
        guard totalRemaining > 0 else { return stages }
        let runway = max(60, assignment.dueDate.timeIntervalSince(now) / 60)

        var updated = stages
        var accumulated = 0
        for item in open {
            accumulated += item.rawRemainingMinutes
            let fraction = Double(accumulated) / Double(totalRemaining)
            let due = now.addingTimeInterval(runway * 60 * fraction)
            if let index = updated.firstIndex(where: { $0.id == item.id }) {
                updated[index].constraints.deadline = min(due, assignment.dueDate)
                updated[index].updatedAt = now
            }
        }
        return updated
    }
}
