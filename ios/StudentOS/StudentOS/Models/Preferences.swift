import Foundation

enum AudioRetentionPolicy: String, Codable, CaseIterable, Hashable {
    case deleteAfterProcessing
    case keep30Days
    case keepUntilSemesterEnd
    case keepForever

    var title: String {
        switch self {
        case .deleteAfterProcessing: return "Delete right after notes are made"
        case .keep30Days: return "Keep for 30 days"
        case .keepUntilSemesterEnd: return "Keep until the semester ends"
        case .keepForever: return "Keep until I delete it"
        }
    }

    func expiry(from date: Date, semesterEnd: Date?, clock: AppClock) -> Date? {
        switch self {
        case .deleteAfterProcessing: return date
        case .keep30Days: return clock.adding(days: 30, to: date)
        case .keepUntilSemesterEnd: return semesterEnd
        case .keepForever: return nil
        }
    }
}

enum ProcessingLocation: String, Codable, CaseIterable, Hashable {
    case onDeviceOnly
    case cloudWithConsent
    case cloudPreferred

    var title: String {
        switch self {
        case .onDeviceOnly: return "On device only"
        case .cloudWithConsent: return "Ask before using the cloud"
        case .cloudPreferred: return "Use the cloud for best quality"
        }
    }

    var explanation: String {
        switch self {
        case .onDeviceOnly:
            return "Transcription and planning run entirely on your iPhone. Nothing leaves the device. Summaries are simpler."
        case .cloudWithConsent:
            return "On-device by default. StudentOS asks each time before sending anything to a model in the cloud."
        case .cloudPreferred:
            return "Transcripts and schedule context are sent to your configured AI provider for the best summaries and planning."
        }
    }
}

struct StudyPreferences: Codable, Hashable {
    var preferredSessionMinutes: Int = 50
    var breakMinutes: Int = 10
    var maxDeepWorkMinutesPerDay: Int = 300
    var maxTotalWorkMinutesPerDay: Int = 480
    var minimumBreakBetweenSessions: Int = 10
    /// Do not plan anything before this minute of day.
    var dayStartMinute: Int = 7 * 60
    /// Do not plan anything after this minute of day.
    var dayEndMinute: Int = 23 * 60
    var protectMealTimes: Bool = true
    var lunchMinute: Int = 13 * 60
    var dinnerMinute: Int = 19 * 60
    var mealMinutes: Int = 40
    var commuteMinutesToCampus: Int = 25
    var wantsMorningBrief: Bool = true
    var morningBriefMinute: Int = 7 * 60 + 45
    var wantsEveningReview: Bool = true
    var eveningReviewMinute: Int = 21 * 60 + 30
    /// Days the user simply refuses to work.
    var protectedWeekdays: Set<Int> = []
    var autoScheduleRevision: Bool = true
    var autoDecomposeAssignments: Bool = true
    var allowWeekendCatchUp: Bool = true
}

struct AIPreferences: Codable, Hashable {
    var processingLocation: ProcessingLocation = .cloudWithConsent
    /// Model identifier used for planning + tutoring when the cloud is enabled.
    var model: String = "claude-sonnet-5"
    /// Larger model used for lecture analysis and exam planning.
    var heavyModel: String = "claude-opus-5"
    var baseURL: String = "https://api.anthropic.com"
    /// Whether the assistant is allowed to push back on the user's requests.
    var allowsPushback: Bool = true
    var verbosity: Verbosity = .calm
    var shareTranscriptsWithCloud: Bool = false
    var shareScheduleWithCloud: Bool = true

    enum Verbosity: String, Codable, CaseIterable, Hashable {
        case terse, calm, detailed
        var title: String {
            switch self {
            case .terse: return "Terse"
            case .calm: return "Calm"
            case .detailed: return "Detailed"
            }
        }
    }
}

struct NotificationPreferences: Codable, Hashable {
    var enabled: Bool = true
    var blockStartReminders: Bool = true
    var minutesBeforeBlock: Int = 5
    var classReminders: Bool = true
    var minutesBeforeClass: Int = 15
    var deadlineRiskAlerts: Bool = true
    var bedtimeNudge: Bool = true
    var reviewDue: Bool = true
    var quietHours: MinuteRange = MinuteRange(23 * 60, 7 * 60)
}

struct UserProfile: Codable, Hashable {
    var name: String = ""
    var institution: String = ""
    var timeZoneIdentifier: String = TimeZone.current.identifier
    var homePlace: PlaceRef?
    var campusPlace: PlaceRef?
    var onboardingCompleted: Bool = false
    var createdAt: Date = Date()
}

struct Preferences: Codable, Hashable {
    var profile = UserProfile()
    var study = StudyPreferences()
    var sleep = SleepModel()
    var ai = AIPreferences()
    var notifications = NotificationPreferences()
    var audioRetention: AudioRetentionPolicy = .keep30Days
    var encryptLocalData: Bool = true
    var analyticsOptIn: Bool = false
}
