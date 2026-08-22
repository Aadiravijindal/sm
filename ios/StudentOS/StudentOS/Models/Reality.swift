import Foundation

/// What actually happened, as opposed to what was planned.
///
/// The separation of PLAN and REALITY is the architectural spine of the app:
/// the planner writes to `ScheduleBlock`s, the world writes to `RealityEntry`s,
/// and every learning signal comes from comparing the two.
struct RealityEntry: Codable, Hashable, Identifiable {
    enum Kind: String, Codable, CaseIterable, Hashable {
        case worked          // time spent on a work item
        case attended        // attended an event
        case missed          // did not attend / did not do
        case slept
        case interrupted
        case idle
        case social
        case exercise
        case travelled
        case other
    }

    var id: UUID = UUID()
    var kind: Kind
    var window: TimeWindow
    var workItemID: UUID?
    var eventID: UUID?
    var blockID: UUID?
    var note: String = ""
    /// 0...1 self-reported quality of the session.
    var quality: Double?
    /// 0...1 self-reported energy at the time.
    var energy: Double?
    var recordedAt: Date = Date()
    var source: String = "user"

    var minutes: Int { window.minutes }
}

/// A single planned unit of time produced by the scheduler.
struct ScheduleBlock: Codable, Hashable, Identifiable {
    enum Subject: Codable, Hashable {
        case event(UUID)
        case work(UUID)
        case review([UUID])       // review item IDs bundled into one sitting
        case sleep
        case buffer
        case freeChoice
    }

    var id: UUID = UUID()
    var window: TimeWindow
    var subject: Subject
    var title: String
    var category: EventCategory
    var demand: EnergyDemand
    var flexibility: Flexibility
    var importance: Importance
    var courseID: UUID?
    var outcome: BlockOutcome = .planned
    /// Human-readable reasons this block exists, shown in the "why?" sheet.
    var rationale: [String] = []
    /// Score the planner assigned; used for explainability and for deciding
    /// what to drop first when the day shrinks.
    var score: Double = 0
    /// Minutes actually completed against this block.
    var completedMinutes: Int = 0
    var isLocked: Bool = false
    var generatedAt: Date = Date()

    var minutes: Int { window.minutes }

    var workItemID: UUID? {
        if case let .work(id) = subject { return id }
        return nil
    }

    var eventID: UUID? {
        if case let .event(id) = subject { return id }
        return nil
    }

    var reviewItemIDs: [UUID] {
        if case let .review(ids) = subject { return ids }
        return []
    }
}

/// One generated plan for a day. Regenerated constantly; the previous version
/// is kept so the app can say "here's what changed and why".
struct DayPlan: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var date: Date
    var blocks: [ScheduleBlock] = []
    var mode: DayMode = .normal
    var generatedAt: Date = Date()
    var summary: String = ""
    /// Items the planner could not fit today, with a reason.
    var deferred: [DeferredItem] = []
    /// Human-readable diff against the previous plan.
    var changes: [PlanChange] = []
    var sleepWindow: TimeWindow?
    var projectedSleepMinutes: Int = 0

    struct DeferredItem: Codable, Hashable, Identifiable {
        var id: UUID = UUID()
        var workItemID: UUID?
        var title: String
        var reason: String
        var suggestedDate: Date?
    }

    struct PlanChange: Codable, Hashable, Identifiable {
        enum Kind: String, Codable, Hashable { case added, moved, shortened, lengthened, removed, unchanged }
        var id: UUID = UUID()
        var kind: Kind
        var title: String
        var detail: String
    }

    func blocks(overlapping window: TimeWindow) -> [ScheduleBlock] {
        blocks.filter { $0.window.overlaps(window) }
    }

    var workMinutes: Int {
        blocks.filter { $0.category.isAcademic }.reduce(0) { $0 + $1.minutes }
    }
}
