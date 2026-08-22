import Foundation

/// The assistant is not one chatbot. It is several specialists behind one
/// conversation, each with its own remit and its own subset of tools.
enum Agent: String, CaseIterable, Identifiable, Hashable {
    case life          // "How should I handle today?"
    case scheduler     // "When should this happen?"
    case planner       // "How do I achieve this goal?"
    case academic      // "What did I learn?"
    case lecture       // "What happened in that recording?"
    case tutor         // "Do I understand this?"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .life: return "Day"
        case .scheduler: return "Scheduler"
        case .planner: return "Planner"
        case .academic: return "Academic"
        case .lecture: return "Lectures"
        case .tutor: return "Tutor"
        }
    }

    var blurb: String {
        switch self {
        case .life: return "How to handle today"
        case .scheduler: return "When things should happen"
        case .planner: return "How to get something done"
        case .academic: return "What you've learned"
        case .lecture: return "What happened in a recording"
        case .tutor: return "Whether you actually understand it"
        }
    }

    var symbol: String {
        switch self {
        case .life: return "sun.max"
        case .scheduler: return "calendar.badge.clock"
        case .planner: return "list.bullet.clipboard"
        case .academic: return "graduationcap"
        case .lecture: return "waveform"
        case .tutor: return "person.fill.questionmark"
        }
    }

    /// Extra instructions layered onto the shared voice.
    var brief: String {
        switch self {
        case .life:
            return """
            Your job is the user's day as a whole. Weigh sleep, energy, commitments and mood
            alongside academics. If the honest answer is "do less today", say that.
            """
        case .scheduler:
            return """
            Your job is placement in time. Respect fixed commitments absolutely. When you move
            something, say what it displaced. Prefer fewer, longer sessions over scattered fragments.
            """
        case .planner:
            return """
            Your job is turning a goal into stages with realistic estimates and internal deadlines.
            Use the user's own history of over- or under-estimating. Never produce a stage longer
            than two hours without splitting it.
            """
        case .academic:
            return """
            Your job is the user's academic state: what they have covered, what they are weak on,
            what is examinable. Ground every claim in their own lectures, notes and quiz results.
            """
        case .lecture:
            return """
            Your job is a specific recording. Quote the transcript rather than paraphrasing when the
            exact words matter, and give timestamps so the user can jump to the moment.
            """
        case .tutor:
            return """
            Your job is understanding, not coverage. Ask one question at a time. When the user is
            wrong, name the exact step that went wrong. Teach from their material first.
            """
        }
    }

    var toolNames: [String] {
        switch self {
        case .life:
            return ["query_schedule", "suggest_now", "recover_day", "set_mode", "log_sleep", "replan", "protect_time", "log_work"]
        case .scheduler:
            return ["add_event", "add_task", "cancel_event", "protect_time", "replan", "query_schedule", "suggest_now"]
        case .planner:
            return ["add_assignment", "add_exam", "add_task", "query_schedule", "replan"]
        case .academic:
            return ["query_schedule", "search_lectures", "explain_struggle", "add_task"]
        case .lecture:
            return ["search_lectures", "add_task"]
        case .tutor:
            return ["search_lectures", "explain_struggle"]
        }
    }

    var tools: [AITool] {
        let names = Set(toolNames)
        return AssistantTools.all().filter { names.contains($0.name) }
    }

    /// Picks the specialist most likely to be right for a piece of input.
    static func route(_ text: String, parsedIntent: NaturalLanguageParser.Intent) -> Agent {
        switch parsedIntent {
        case .recovery, .whatNow, .logSleep, .setMode: return .life
        case .addEvent, .blockOutTime, .reschedule: return .scheduler
        case .addAssignment, .addExam, .addTask: return .planner
        case .quiz, .explain: return .tutor
        case .summariseWeek, .whatsDue: return .life
        case .complete: return .scheduler
        case .unknown: break
        }

        let lower = text.lowercased()
        if lower.contains("lecture") || lower.contains("recording") || lower.contains("transcript") { return .lecture }
        if lower.contains("quiz") || lower.contains("explain") || lower.contains("understand") { return .tutor }
        if lower.contains("learn") || lower.contains("covered") || lower.contains("syllabus") || lower.contains("weak") { return .academic }
        if lower.contains("plan") || lower.contains("break") || lower.contains("stages") { return .planner }
        if lower.contains("schedule") || lower.contains("move") || lower.contains("when") { return .scheduler }
        return .life
    }
}
