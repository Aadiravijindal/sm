import Foundation

struct Semester: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var startDate: Date
    var endDate: Date
    var isCurrent: Bool = true
    /// Dates with no teaching (reading weeks, holidays).
    var breakDays: Set<Date> = []

    func contains(_ date: Date) -> Bool { date >= startDate && date <= endDate }
}

struct Professor: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var email: String = ""
    var officeHours: String = ""
    var notes: String = ""
}

struct Course: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var code: String
    var title: String
    var colorHex: String = "#5B8CEA"
    var professorIDs: [UUID] = []
    var semesterID: UUID?
    var credits: Double?
    var syllabusText: String = ""
    /// Ordered list of syllabus topics, used to seed the knowledge graph.
    var syllabusTopics: [String] = []
    var defaultLocation: PlaceRef?
    var lmsURL: String?
    var isActive: Bool = true
    /// How much this course matters to the student right now.
    var priority: Importance = .normal

    var displayName: String { code.isEmpty ? title : "\(code) · \(title)" }
    var shortName: String { code.isEmpty ? title : code }
}

struct Assignment: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var courseID: UUID?
    var title: String
    var details: String = ""
    var dueDate: Date
    var weightPercent: Double?
    var estimatedMinutes: Int = 240
    var status: TaskStatus = .notStarted
    /// The `WorkItem` stages generated from this assignment.
    var stageTaskIDs: [UUID] = []
    var submittedAt: Date?
    var externalID: String?
    var importance: Importance = .high
    var createdAt: Date = Date()

    var isOpen: Bool { status.isOpen }
}

struct Exam: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var courseID: UUID?
    var title: String
    var date: Date
    var durationMinutes: Int = 120
    var location: PlaceRef?
    var weightPercent: Double?
    /// Topics that will be examined; drives revision planning.
    var topicConceptIDs: [UUID] = []
    var revisionStartedAt: Date?
    var targetHoursOfRevision: Double = 12
    var importance: Importance = .critical

    var window: TimeWindow { TimeWindow(start: date, minutes: durationMinutes) }
}
