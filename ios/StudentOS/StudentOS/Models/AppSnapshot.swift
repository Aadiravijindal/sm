import Foundation

/// The entire persisted state of the app, as one Codable value.
///
/// Keeping everything in a single snapshot makes export, deletion, encryption
/// and undo trivially correct — all of which are privacy requirements here,
/// not nice-to-haves.
struct AppSnapshot: Codable, Hashable {
    var schemaVersion: Int = 1

    var preferences = Preferences()

    var semesters: [Semester] = []
    var courses: [Course] = []
    var professors: [Professor] = []
    var series: [EventSeries] = []
    var events: [ScheduledEvent] = []
    var assignments: [Assignment] = []
    var exams: [Exam] = []
    var workItems: [WorkItem] = []

    var lectures: [Lecture] = []
    var knowledge = KnowledgeGraph()
    var reviewItems: [ReviewItem] = []
    var reviewGrades: [ReviewGrade] = []
    var quizQuestions: [QuizQuestion] = []
    var quizAttempts: [QuizAttempt] = []

    var plans: [DayPlan] = []
    var reality: [RealityEntry] = []
    var sleepRecords: [SleepRecord] = []
    var energyProfile: EnergyProfile = .default
    var estimation = EstimationModel()
    var modeOverride: DayMode?
    var modeOverrideExpiry: Date?

    var conversations: [Conversation] = []
    var places: [PlaceRef] = []

    var lastPlannedAt: Date?

    // MARK: - Lookups

    func course(_ id: UUID?) -> Course? {
        guard let id else { return nil }
        return courses.first { $0.id == id }
    }

    func workItem(_ id: UUID) -> WorkItem? { workItems.first { $0.id == id } }
    func event(_ id: UUID) -> ScheduledEvent? { events.first { $0.id == id } }
    func assignment(_ id: UUID) -> Assignment? { assignments.first { $0.id == id } }
    func lecture(_ id: UUID) -> Lecture? { lectures.first { $0.id == id } }
    func reviewItem(_ id: UUID) -> ReviewItem? { reviewItems.first { $0.id == id } }
    func quizQuestion(_ id: UUID) -> QuizQuestion? { quizQuestions.first { $0.id == id } }

    var currentSemester: Semester? {
        semesters.first { $0.isCurrent } ?? semesters.first
    }

    var activeCourses: [Course] {
        courses.filter(\.isActive).sorted { $0.shortName < $1.shortName }
    }

    var openWorkItems: [WorkItem] {
        workItems.filter(\.isOpen)
    }

    func plan(for date: Date, clock: AppClock) -> DayPlan? {
        plans.first { clock.isSameDay($0.date, date) }
    }

    func events(on date: Date, clock: AppClock) -> [ScheduledEvent] {
        let day = clock.day(date)
        return events.filter { !$0.isCancelled && $0.window.overlaps(day) }
            .sorted { $0.window.start < $1.window.start }
    }

    func realityEntries(on date: Date, clock: AppClock) -> [RealityEntry] {
        let day = clock.day(date)
        return reality.filter { $0.window.overlaps(day) }.sorted { $0.window.start < $1.window.start }
    }

    func nextExam(after date: Date) -> Exam? {
        exams.filter { $0.date > date }.min { $0.date < $1.date }
    }

    func upcomingDeadlines(from date: Date, within days: Int, clock: AppClock) -> [WorkItem] {
        let horizon = clock.adding(days: days, to: date)
        return workItems
            .filter { $0.isOpen }
            .filter { item in
                guard let d = item.deadline else { return false }
                return d >= date && d <= horizon
            }
            .sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }
    }
}

/// A stored assistant conversation.
struct Conversation: Codable, Hashable, Identifiable {
    struct Message: Codable, Hashable, Identifiable {
        enum Role: String, Codable, Hashable { case user, assistant, system, tool }
        var id: UUID = UUID()
        var role: Role
        var text: String
        var date: Date = Date()
        /// Names of actions the assistant took as part of this message.
        var actions: [String] = []
        /// Set when the assistant proposed something the user can apply/undo.
        var proposalID: UUID?
        var isError: Bool = false
    }

    var id: UUID = UUID()
    var title: String = "New conversation"
    var messages: [Message] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    /// Which specialised agent this thread is addressed to, if any.
    var agent: String?
}
