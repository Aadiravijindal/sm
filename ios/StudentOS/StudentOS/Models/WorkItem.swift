import Foundation

/// A piece of work that needs *time*, not a *slot*.
///
/// The user never places these. They describe the work; the scheduler decides
/// when it happens, and re-decides every time reality moves.
struct WorkItem: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var details: String = ""
    var category: EventCategory = .study
    var status: TaskStatus = .notStarted
    var constraints: ConstraintSet = ConstraintSet()

    /// The user's (or the AI's) estimate of total effort, in minutes.
    var estimatedMinutes: Int = 60
    /// Minutes actually logged against this item.
    var loggedMinutes: Int = 0
    /// Optional explicit completion fraction, if the user judges by progress
    /// rather than time (e.g. "62% of the report written").
    var manualProgress: Double?

    var courseID: UUID?
    var assignmentID: UUID?
    var conceptIDs: [UUID] = []
    /// Set when the item is a stage of a larger decomposed piece of work.
    var parentID: UUID?
    var stageIndex: Int?

    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var completedAt: Date?
    /// Set by the user when they want this pinned to a specific time.
    var pinnedStart: Date?
    var isArchived: Bool = false

    init(
        id: UUID = UUID(),
        title: String,
        details: String = "",
        category: EventCategory = .study,
        status: TaskStatus = .notStarted,
        constraints: ConstraintSet = ConstraintSet(),
        estimatedMinutes: Int = 60,
        loggedMinutes: Int = 0,
        manualProgress: Double? = nil,
        courseID: UUID? = nil,
        assignmentID: UUID? = nil,
        conceptIDs: [UUID] = [],
        parentID: UUID? = nil,
        stageIndex: Int? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        completedAt: Date? = nil,
        pinnedStart: Date? = nil,
        isArchived: Bool = false
    ) {
        self.id = id
        self.title = title
        self.details = details
        self.category = category
        self.status = status
        self.constraints = constraints
        self.estimatedMinutes = max(5, estimatedMinutes)
        self.loggedMinutes = loggedMinutes
        self.manualProgress = manualProgress
        self.courseID = courseID
        self.assignmentID = assignmentID
        self.conceptIDs = conceptIDs
        self.parentID = parentID
        self.stageIndex = stageIndex
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
        self.pinnedStart = pinnedStart
        self.isArchived = isArchived
    }

    /// 0...1 completion.
    var progress: Double {
        if status == .done { return 1 }
        if let manualProgress { return min(1, max(0, manualProgress)) }
        guard estimatedMinutes > 0 else { return 0 }
        return min(1, Double(loggedMinutes) / Double(estimatedMinutes))
    }

    /// Effort still believed to be required, before estimation bias correction.
    var rawRemainingMinutes: Int {
        if status == .done || status == .dropped { return 0 }
        if let manualProgress {
            return max(0, Int(Double(estimatedMinutes) * (1 - min(1, max(0, manualProgress)))))
        }
        return max(0, estimatedMinutes - loggedMinutes)
    }

    var isOpen: Bool { status.isOpen && !isArchived }

    var deadline: Date? { constraints.deadline }

    mutating func log(minutes: Int, at date: Date) {
        loggedMinutes += max(0, minutes)
        updatedAt = date
        if status == .notStarted && minutes > 0 { status = .inProgress }
        if rawRemainingMinutes == 0 && manualProgress == nil && status != .done {
            // Time exhausted but the user has not said it is finished — the
            // planner keeps offering it, but stops treating the estimate as truth.
            status = .inProgress
        }
    }

    mutating func complete(at date: Date) {
        status = .done
        completedAt = date
        updatedAt = date
        manualProgress = 1
    }
}

/// A template that turns "CS project, due Sep 4" into a real plan of stages.
struct WorkBreakdown: Codable, Hashable {
    struct Stage: Codable, Hashable, Identifiable {
        var id: UUID = UUID()
        var title: String
        var minutes: Int
        var demand: EnergyDemand
        /// Fraction of the deadline runway by which this stage should be done.
        var dueFraction: Double
        var dependsOnPrevious: Bool = true
    }

    var stages: [Stage]

    var totalMinutes: Int { stages.reduce(0) { $0 + $1.minutes } }
}
