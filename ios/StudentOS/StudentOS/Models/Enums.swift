import Foundation

/// How much freedom the scheduler has to move something.
///
/// This is the single most important field in the whole data model: it is what
/// stops the AI from "helpfully" moving your exam.
enum Flexibility: String, Codable, CaseIterable, Hashable {
    /// Never moved automatically. Classes, exams, appointments, flights.
    case fixed
    /// Freely movable within its constraints. Revision, gym, assignment work.
    case flexible
    /// Movable, but moving it has a social or personal cost the AI must surface.
    case soft

    var title: String {
        switch self {
        case .fixed: return "Fixed"
        case .flexible: return "Flexible"
        case .soft: return "Negotiable"
        }
    }

    var explanation: String {
        switch self {
        case .fixed: return "I will never move this on my own."
        case .flexible: return "I can move this whenever it helps."
        case .soft: return "I can move this, but I'll tell you what it costs."
        }
    }

    /// Penalty applied when the planner displaces an already-committed item.
    var displacementCost: Double {
        switch self {
        case .fixed: return .infinity
        case .soft: return 40
        case .flexible: return 2
        }
    }
}

/// The kind of cognitive/physical demand an item makes.
///
/// Used to match work against the user's learned energy curve.
enum EnergyDemand: String, Codable, CaseIterable, Hashable {
    case deep        // algorithms, proofs, writing, hard programming
    case medium      // problem sets, reading with intent
    case light       // flashcards, re-watching a lecture, tidying notes
    case physical    // gym, sport, walking
    case admin       // email, forms, planning, errands
    case creative    // design, brainstorming, drafting
    case social      // friends, calls, dinner
    case rest        // naps, breaks, downtime

    var title: String {
        switch self {
        case .deep: return "Deep work"
        case .medium: return "Medium focus"
        case .light: return "Light focus"
        case .physical: return "Physical"
        case .admin: return "Admin"
        case .creative: return "Creative"
        case .social: return "Social"
        case .rest: return "Rest"
        }
    }

    var symbol: String {
        switch self {
        case .deep: return "brain.head.profile"
        case .medium: return "book"
        case .light: return "list.bullet.rectangle"
        case .physical: return "figure.run"
        case .admin: return "tray.full"
        case .creative: return "paintbrush.pointed"
        case .social: return "person.2"
        case .rest: return "moon.zzz"
        }
    }

    /// How much the *quality* of this work depends on being alert (0...1).
    /// Deep work in a trough is nearly wasted; admin work barely cares.
    var focusSensitivity: Double {
        switch self {
        case .deep: return 1.0
        case .creative: return 0.85
        case .medium: return 0.6
        case .light: return 0.3
        case .admin: return 0.2
        case .physical: return 0.35
        case .social: return 0.1
        case .rest: return 0.0
        }
    }

    /// How much doing this drains the user, per hour, in "focus units".
    var drainPerHour: Double {
        switch self {
        case .deep: return 1.0
        case .creative: return 0.75
        case .medium: return 0.55
        case .light: return 0.25
        case .admin: return 0.3
        case .physical: return 0.5
        case .social: return 0.2
        case .rest: return -0.6
        }
    }
}

/// Importance is "does this matter", separate from urgency, which is derived
/// from the deadline. Keeping them apart is what lets the planner say
/// "this is urgent but it doesn't matter — drop it".
enum Importance: Int, Codable, CaseIterable, Hashable, Comparable {
    case trivial = 0
    case low = 1
    case normal = 2
    case high = 3
    case critical = 4

    static func < (lhs: Importance, rhs: Importance) -> Bool { lhs.rawValue < rhs.rawValue }

    var title: String {
        switch self {
        case .trivial: return "Trivial"
        case .low: return "Low"
        case .normal: return "Normal"
        case .high: return "High"
        case .critical: return "Critical"
        }
    }

    var weight: Double {
        switch self {
        case .trivial: return 0.25
        case .low: return 0.6
        case .normal: return 1.0
        case .high: return 1.8
        case .critical: return 3.2
        }
    }
}

/// The optimisation strategy currently in force.
///
/// The scheduler does not have one objective function — it has several, and the
/// mode picks which one is active. This is what makes "recovery" feel different
/// from "a normal Tuesday".
enum DayMode: String, Codable, CaseIterable, Hashable {
    case normal
    case recovery      // behind, needs to claw back without panic
    case exhausted     // underslept / depleted; protect the human
    case exam          // academic performance dominates
    case deadline      // imminent hard deadlines dominate
    case free          // unexpected open time, opportunistic
    case travel        // fragmented, low-equipment time

    var title: String {
        switch self {
        case .normal: return "Normal"
        case .recovery: return "Recovery"
        case .exhausted: return "Exhausted"
        case .exam: return "Exam mode"
        case .deadline: return "Deadline mode"
        case .free: return "Free time"
        case .travel: return "Travel"
        }
    }

    var blurb: String {
        switch self {
        case .normal: return "Things are roughly on plan."
        case .recovery: return "You're behind. We're clawing it back gently."
        case .exhausted: return "You're depleted. Protecting you comes first."
        case .exam: return "Everything bends around the exam."
        case .deadline: return "Imminent deadlines take the whole stage."
        case .free: return "Unexpected time. Let's use it well."
        case .travel: return "Fragmented time. Light work only."
        }
    }

    var symbol: String {
        switch self {
        case .normal: return "circle.dashed"
        case .recovery: return "arrow.uturn.up"
        case .exhausted: return "battery.25"
        case .exam: return "graduationcap"
        case .deadline: return "flame"
        case .free: return "sparkles"
        case .travel: return "airplane"
        }
    }
}

/// What actually happened to a planned block.
enum BlockOutcome: String, Codable, CaseIterable, Hashable {
    case planned
    case inProgress
    case completed
    case partiallyCompleted
    case skipped
    case missed
    case cancelled
}

enum TaskStatus: String, Codable, CaseIterable, Hashable {
    case notStarted
    case inProgress
    case blocked
    case done
    case dropped

    var isOpen: Bool { self == .notStarted || self == .inProgress || self == .blocked }
}

enum RiskLevel: String, Codable, CaseIterable, Hashable, Comparable {
    case none
    case low
    case medium
    case high
    case critical

    private var order: Int {
        switch self {
        case .none: return 0
        case .low: return 1
        case .medium: return 2
        case .high: return 3
        case .critical: return 4
        }
    }

    static func < (lhs: RiskLevel, rhs: RiskLevel) -> Bool { lhs.order < rhs.order }

    var title: String {
        switch self {
        case .none: return "On track"
        case .low: return "Low risk"
        case .medium: return "Watch this"
        case .high: return "High risk"
        case .critical: return "Will miss"
        }
    }
}

enum EventCategory: String, Codable, CaseIterable, Hashable {
    case lecture
    case tutorial
    case lab
    case exam
    case assignmentWork
    case study
    case revision
    case reading
    case project
    case meeting
    case appointment
    case commute
    case meal
    case exercise
    case social
    case leisure
    case chore
    case sleep
    case buffer

    var title: String {
        switch self {
        case .lecture: return "Lecture"
        case .tutorial: return "Tutorial"
        case .lab: return "Lab"
        case .exam: return "Exam"
        case .assignmentWork: return "Assignment"
        case .study: return "Study"
        case .revision: return "Revision"
        case .reading: return "Reading"
        case .project: return "Project"
        case .meeting: return "Meeting"
        case .appointment: return "Appointment"
        case .commute: return "Commute"
        case .meal: return "Meal"
        case .exercise: return "Exercise"
        case .social: return "Social"
        case .leisure: return "Leisure"
        case .chore: return "Chore"
        case .sleep: return "Sleep"
        case .buffer: return "Buffer"
        }
    }

    var symbol: String {
        switch self {
        case .lecture, .tutorial: return "person.bust"
        case .lab: return "testtube.2"
        case .exam: return "doc.badge.clock"
        case .assignmentWork: return "square.and.pencil"
        case .study, .revision, .reading: return "book"
        case .project: return "hammer"
        case .meeting: return "person.2.wave.2"
        case .appointment: return "calendar.badge.clock"
        case .commute: return "tram"
        case .meal: return "fork.knife"
        case .exercise: return "figure.run"
        case .social: return "party.popper"
        case .leisure: return "gamecontroller"
        case .chore: return "basket"
        case .sleep: return "bed.double"
        case .buffer: return "arrow.left.and.right"
        }
    }

    var defaultDemand: EnergyDemand {
        switch self {
        case .lecture, .tutorial, .lab: return .medium
        case .exam: return .deep
        case .assignmentWork, .project: return .deep
        case .study: return .deep
        case .revision: return .medium
        case .reading: return .medium
        case .meeting: return .social
        case .appointment, .chore: return .admin
        case .commute: return .light
        case .meal: return .rest
        case .exercise: return .physical
        case .social: return .social
        case .leisure, .sleep, .buffer: return .rest
        }
    }

    var isAcademic: Bool {
        switch self {
        case .lecture, .tutorial, .lab, .exam, .assignmentWork, .study, .revision, .reading, .project:
            return true
        default:
            return false
        }
    }
}
