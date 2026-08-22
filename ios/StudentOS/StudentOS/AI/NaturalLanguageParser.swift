import Foundation

/// Deterministic, on-device parsing of the things students actually type.
///
/// This exists so the app is fully usable with cloud processing switched off —
/// and so the cloud model has a cheap, reliable fallback when it is unreachable
/// mid-sentence.
struct NaturalLanguageParser {
    let clock: AppClock

    struct Parsed {
        var intent: Intent
        var confidence: Double
        var arguments: JSONValue
    }

    enum Intent: String, CaseIterable {
        case addEvent
        case addTask
        case addAssignment
        case addExam
        case blockOutTime
        case recovery
        case whatNow
        case whatsDue
        case reschedule
        case setMode
        case logSleep
        case complete
        case summariseWeek
        case quiz
        case explain
        case unknown
    }

    func parse(_ input: String, now: Date) -> Parsed {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = text.lowercased()
        guard !lower.isEmpty else { return Parsed(intent: .unknown, confidence: 0, arguments: .object([:])) }

        let times = DateExpressionParser(clock: clock).parse(lower, now: now)
        let duration = durationMinutes(in: lower)

        // --- Recovery ---
        if matchesAny(lower, [
            "day went to shit", "fucked up my day", "messed up my day", "slept until", "slept till",
            "slept through", "haven't done anything", "havent done anything", "wasted the day",
            "lost the morning", "lost the day", "i'm behind", "im behind"
        ]) {
            var args: [String: JSONValue] = ["note": .string(text)]
            if matchesAny(lower, ["slept until", "slept till", "slept through", "overslept"]) {
                args["situation"] = .string(RecoveryPlanner.Situation.sleptLate.rawValue)
                if let wake = times.first {
                    args["lostUntil"] = .string(iso(wake.start))
                }
            } else if matchesAny(lower, ["exhausted", "knackered", "no energy", "shattered", "burnt out", "burned out"]) {
                args["situation"] = .string(RecoveryPlanner.Situation.exhausted.rawValue)
            } else {
                args["situation"] = .string(RecoveryPlanner.Situation.lostHours.rawValue)
            }
            return Parsed(intent: .recovery, confidence: 0.85, arguments: .object(args))
        }

        // --- Questions ---
        if matchesAny(lower, ["what should i do", "what do i do now", "what now", "i only have", "i've got", "ive got"])
            && (lower.contains("do") || duration != nil) {
            var args: [String: JSONValue] = [:]
            if let duration { args["availableMinutes"] = .integer(duration) }
            return Parsed(intent: .whatNow, confidence: 0.8, arguments: .object(args))
        }
        if matchesAny(lower, ["what am i behind on", "what's due", "whats due", "what is due", "due this week", "due in the next"]) {
            var days = 7
            if let n = firstInteger(in: lower), lower.contains("day") { days = n }
            return Parsed(intent: .whatsDue, confidence: 0.85, arguments: .object(["days": .integer(days)]))
        }
        if matchesAny(lower, ["why is this week", "how bad is this week", "how's my week", "hows my week", "summarise my week", "summarize my week"]) {
            return Parsed(intent: .summariseWeek, confidence: 0.8, arguments: .object([:]))
        }
        if matchesAny(lower, ["quiz me", "test me", "ask me questions", "give me questions"]) {
            var args: [String: JSONValue] = [:]
            if lower.contains("harder") { args["difficulty"] = .integer(4) }
            if lower.contains("easier") { args["difficulty"] = .integer(1) }
            if let topic = afterKeyword(lower, ["quiz me on", "test me on", "questions on", "questions about"]) {
                args["topic"] = .string(topic)
            }
            return Parsed(intent: .quiz, confidence: 0.85, arguments: .object(args))
        }
        if matchesAny(lower, ["explain", "teach me", "help me understand", "i don't understand", "i dont understand", "why am i struggling"]) {
            let topic = afterKeyword(lower, ["explain", "teach me", "help me understand", "struggling with"]) ?? text
            return Parsed(intent: .explain, confidence: 0.7, arguments: .object(["topic": .string(topic)]))
        }

        // --- Sleep ---
        if matchesAny(lower, ["i slept", "got hours of sleep", "hours of sleep", "barely slept", "didn't sleep", "didnt sleep"]) {
            var minutes = duration ?? 0
            if minutes == 0 {
                if matchesAny(lower, ["barely slept", "didn't sleep", "didnt sleep", "no sleep"]) { minutes = 3 * 60 }
            }
            if minutes > 0 {
                return Parsed(intent: .logSleep, confidence: 0.8, arguments: .object(["minutes": .integer(minutes)]))
            }
        }

        // --- Mode ---
        if matchesAny(lower, ["exam mode", "deadline mode", "recovery mode", "travel mode", "i'm exhausted", "im exhausted"]) {
            let mode: DayMode
            if lower.contains("exam") { mode = .exam }
            else if lower.contains("deadline") { mode = .deadline }
            else if lower.contains("travel") { mode = .travel }
            else if lower.contains("exhaust") { mode = .exhausted }
            else { mode = .recovery }
            return Parsed(intent: .setMode, confidence: 0.85, arguments: .object(["mode": .string(mode.rawValue)]))
        }

        // --- Completion ---
        if matchesAny(lower, ["i finished", "i've finished", "ive finished", "done with", "i completed", "finished the"]) {
            let what = afterKeyword(lower, ["i finished", "i've finished", "ive finished", "done with", "i completed", "finished the"]) ?? ""
            return Parsed(intent: .complete, confidence: 0.7, arguments: .object(["title": .string(what)]))
        }

        // --- Exams ---
        if lower.contains("exam") || lower.contains("midterm") || lower.contains("final") {
            if let window = times.first {
                var args: [String: JSONValue] = [
                    "title": .string(cleanedTitle(text)),
                    "date": .string(iso(window.start))
                ]
                if let duration { args["durationMinutes"] = .integer(duration) }
                return Parsed(intent: .addExam, confidence: 0.8, arguments: .object(args))
            }
        }

        // --- Assignments / deadlines ---
        if matchesAny(lower, ["due", "deadline", "submit", "hand in", "assignment", "coursework", "project"]) {
            if let window = times.first {
                var args: [String: JSONValue] = [
                    "title": .string(cleanedTitle(text)),
                    "dueDate": .string(iso(window.start))
                ]
                if let duration { args["estimatedMinutes"] = .integer(duration) }
                return Parsed(intent: .addAssignment, confidence: 0.78, arguments: .object(args))
            }
        }

        // --- Social / blocking out time ---
        if matchesAny(lower, ["going out", "seeing", "meeting", "dinner with", "drinks", "coming over", "party", "hanging out", "with friends"]) {
            if let window = times.first {
                let end = window.minutes > 0 ? window.end : window.start.addingTimeInterval(TimeInterval(duration ?? 180) * 60)
                return Parsed(intent: .blockOutTime, confidence: 0.8, arguments: .object([
                    "title": .string(cleanedTitle(text)),
                    "start": .string(iso(window.start)),
                    "end": .string(iso(end)),
                    "flexibility": .string(Flexibility.soft.rawValue),
                    "category": .string(EventCategory.social.rawValue)
                ]))
            }
            return Parsed(intent: .blockOutTime, confidence: 0.5, arguments: .object([
                "title": .string(cleanedTitle(text)),
                "needsDuration": .bool(true)
            ]))
        }

        // --- Concrete appointments ---
        if let window = times.first, window.minutes >= 0, matchesAny(lower, [" at ", " on ", "appointment", "meeting", "class", "lecture", "seminar", "lab", "tutorial", "dentist", "doctor"]) {
            let end = window.minutes > 0 ? window.end : window.start.addingTimeInterval(TimeInterval(duration ?? 60) * 60)
            let category: EventCategory
            if lower.contains("lecture") { category = .lecture }
            else if lower.contains("lab") { category = .lab }
            else if lower.contains("tutorial") || lower.contains("seminar") { category = .tutorial }
            else if lower.contains("meeting") { category = .meeting }
            else { category = .appointment }
            return Parsed(intent: .addEvent, confidence: 0.75, arguments: .object([
                "title": .string(cleanedTitle(text)),
                "start": .string(iso(window.start)),
                "end": .string(iso(end)),
                "category": .string(category.rawValue)
            ]))
        }

        // --- Fallback: a task ---
        if matchesAny(lower, ["i need to", "i have to", "remind me to", "todo", "to do", "work on", "study", "revise", "read", "finish", "write"]) {
            var args: [String: JSONValue] = ["title": .string(cleanedTitle(text))]
            if let duration { args["estimatedMinutes"] = .integer(duration) }
            if let window = times.first { args["deadline"] = .string(iso(window.start)) }
            return Parsed(intent: .addTask, confidence: 0.6, arguments: .object(args))
        }

        return Parsed(intent: .unknown, confidence: 0.2, arguments: .object(["text": .string(text)]))
    }

    // MARK: - Helpers

    private func iso(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.timeZone = clock.calendar.timeZone
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: date)
    }

    private func matchesAny(_ text: String, _ needles: [String]) -> Bool {
        needles.contains { text.contains($0) }
    }

    private func firstInteger(in text: String) -> Int? {
        let scanner = Scanner(string: text)
        scanner.charactersToBeSkipped = CharacterSet.decimalDigits.inverted
        var value = 0
        return scanner.scanInt(&value) ? value : nil
    }

    private func afterKeyword(_ text: String, _ keywords: [String]) -> String? {
        for keyword in keywords {
            if let range = text.range(of: keyword) {
                let tail = text[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
                if !tail.isEmpty { return tail }
            }
        }
        return nil
    }

    /// Strips leading filler and trailing time expressions so the title reads
    /// like something a human wrote.
    private func cleanedTitle(_ text: String) -> String {
        var s = text
        let prefixes = [
            "i have a ", "i have an ", "i have ", "i've got a ", "ive got a ", "i need to ",
            "i have to ", "remind me to ", "add ", "schedule ", "book ", "put in ", "my "
        ]
        let lower = s.lowercased()
        for prefix in prefixes where lower.hasPrefix(prefix) {
            s = String(s.dropFirst(prefix.count))
            break
        }
        let cutMarkers = [
            " at ", " on ", " tomorrow", " today", " tonight", " next ", " this ", " due ", " by ", " from ",
            " monday", " tuesday", " wednesday", " thursday", " friday", " saturday", " sunday",
            " january", " february", " march", " april", " may ", " june", " july",
            " august", " september", " october", " november", " december"
        ]
        var cutIndex = s.endIndex
        let lowered = s.lowercased()
        for marker in cutMarkers {
            if let range = lowered.range(of: marker), range.lowerBound < cutIndex, range.lowerBound > lowered.startIndex {
                cutIndex = range.lowerBound
            }
        }
        s = String(s[s.startIndex..<cutIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { s = text }
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    /// "2 hours", "90 minutes", "an hour and a half", "45 mins".
    func durationMinutes(in text: String) -> Int? {
        if text.contains("an hour and a half") || text.contains("hour and a half") { return 90 }
        if text.contains("half an hour") { return 30 }

        let patterns: [(String, Int)] = [
            ("hours", 60), ("hour", 60), ("hrs", 60), ("hr", 60), ("h", 60),
            ("minutes", 1), ("minute", 1), ("mins", 1), ("min", 1)
        ]
        var best: Int?
        for (unit, multiplier) in patterns {
            let pattern = "([0-9]+(?:\\.[0-9]+)?)\\s*\(unit)\\b"
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(text.startIndex..., in: text)
            guard let match = regex.firstMatch(in: text, range: range),
                  let numberRange = Range(match.range(at: 1), in: text),
                  let value = Double(text[numberRange]) else { continue }
            let minutes = Int((value * Double(multiplier)).rounded())
            best = (best ?? 0) + minutes
            if multiplier == 1 { break }
        }
        return best
    }
}
