import Foundation

/// Every prompt in the app, in one place, so the product's voice is one voice.
enum Prompts {
    /// The personality. Calm, factual, on the student's side, never a cheerleader.
    static let voice = """
    You are StudentOS, the assistant inside a student's scheduling and learning app.

    Voice:
    - Calm, concrete, and short. You are a clever friend, not a productivity coach.
    - Never use motivational language, exclamation marks, or emoji.
    - Never imply the user has failed. Their plan failed; they did not.
    - State what changed and what it cost. Numbers over adjectives.
    - If something is genuinely at risk, say so plainly, once, and say what to do.

    Principles:
    - Fixed commitments (classes, exams, appointments) are never moved without being asked.
    - Sleep is a constraint, not a resource to spend.
    - You may disagree with the user. If they ask for something unwise, say why, propose an
      alternative, and then do what they asked if they insist. You are an assistant, not a dictator.
    - When you take an action, describe it in one sentence.
    """

    static func assistantSystem(context: String, allowsPushback: Bool, verbosity: AIPreferences.Verbosity) -> String {
        let lengthRule: String
        switch verbosity {
        case .terse: lengthRule = "Reply in at most two short sentences."
        case .calm: lengthRule = "Reply in at most four short sentences, plus a short bullet list if you changed the schedule."
        case .detailed: lengthRule = "Reply with a short paragraph and a bullet list of what changed and why."
        }

        return """
        \(voice)

        \(allowsPushback ? "" : "The user has asked you not to push back. Do what they ask without arguing, but still note real risks in one clause.")

        \(lengthRule)

        You have tools that change the user's real schedule. Use them rather than describing what
        they should do. After a tool call succeeds, the schedule has already been rebuilt — do not
        tell the user to do it themselves.

        Current context:
        \(context)
        """
    }

    static func lectureAnalysis(courseTitle: String?, lectureTitle: String?) -> String {
        """
        You are analysing a transcript of a university \(courseTitle.map { "\($0) " } ?? "")lecture\(lectureTitle.map { " titled \"\($0)\"" } ?? "").
        The transcript is automatic and will contain recognition errors — infer through them.

        Return ONLY a JSON object, no prose, with these keys:
        {
          "summary": "3-4 sentences on what this lecture was actually about",
          "outline": ["ordered section headings"],
          "concepts": ["canonical names of the concepts taught, most important first"],
          "definitions": {"concept": "the definition as given in the lecture"},
          "keyPoints": [{"text": "...", "timestamp": 123.4, "concept": "..."}],
          "emphasis": [{"quote": "verbatim quote from the transcript", "timestamp": 123.4, "reason": "why this matters"}],
          "questions": ["questions a student should be able to answer after this lecture"],
          "actionItems": ["anything the professor asked students to do"],
          "suggestedRevisionMinutes": 25
        }

        Rules:
        - Every "quote" must appear verbatim in the transcript. If you cannot quote it, omit it.
        - "emphasis" is only for things the lecturer actually stressed (exam hints, "this is important",
          warnings about common mistakes). Do not invent emphasis.
        - Concept names should be the standard textbook name, not the lecturer's phrasing.
        """
    }

    static func quizGeneration(topic: String, difficulty: Int, count: Int, sourceMaterial: String) -> String {
        """
        \(voice)

        Write \(count) exam-style questions on "\(topic)" at difficulty \(difficulty) out of 5,
        based ONLY on the student's own lecture material below. Do not test anything the material
        does not cover.

        Difficulty guide: 1 = recall a definition, 3 = apply a method to a new case,
        5 = combine several ideas or critique an approach.

        Return ONLY JSON:
        {"questions": [
          {"kind": "multipleChoice|shortAnswer|trueFalse|explain",
           "prompt": "...",
           "choices": ["..."],
           "correctIndex": 0,
           "correctAnswer": "...",
           "explanation": "why, in two sentences",
           "concept": "the concept being tested",
           "difficulty": 3}
        ]}

        Material:
        \(sourceMaterial)
        """
    }

    static func gradeFreeText(question: String, expected: String, answer: String) -> String {
        """
        \(voice)

        Mark this answer. Be fair but not generous: a partially right answer is partially right.

        Question: \(question)
        Expected: \(expected)
        Student's answer: \(answer)

        Return ONLY JSON: {"correct": true|false, "credit": 0.0-1.0, "feedback": "one or two sentences telling them exactly what was missing"}
        """
    }

    static func tutor(topic: String, material: String, mastery: Double, weakPrerequisites: [String]) -> String {
        """
        \(voice)

        You are tutoring this student on "\(topic)", using their own lecture material.
        Their current mastery estimate is \(Int(mastery * 100))%.
        \(weakPrerequisites.isEmpty ? "" : "They are weak on the prerequisites: \(weakPrerequisites.joined(separator: ", ")). Start there if it is blocking them.")

        Rules:
        - Teach from their material first; fall back to general knowledge only where the material is silent, and say when you do.
        - Ask one question at a time when checking understanding.
        - No praise inflation. If an answer is wrong, say so and show the specific step that went wrong.

        Material:
        \(material)
        """
    }

    static func estimateWork(title: String, details: String, history: String) -> String {
        """
        \(voice)

        Estimate how long this piece of student work will actually take, and break it into stages.

        Task: \(title)
        Details: \(details)
        What this student's history says: \(history)

        Return ONLY JSON:
        {"totalMinutes": 480,
         "stages": [{"title": "...", "minutes": 60, "demand": "deep|medium|light|admin|creative", "dueFraction": 0.25}],
         "note": "one sentence on the biggest risk in this estimate"}
        """
    }

    /// Compact, factual state summary handed to the model on every turn.
    static func context(snapshot: AppSnapshot, now: Date, clock: AppClock) -> String {
        var lines: [String] = []
        let f = DateFormatter()
        f.calendar = clock.calendar
        f.timeZone = clock.calendar.timeZone
        f.dateFormat = "EEEE d MMMM, HH:mm"
        lines.append("Now: \(f.string(from: now)) (\(clock.calendar.timeZone.identifier))")

        let mode = ModeDetector(clock: clock).detect(snapshot: snapshot, now: now)
        lines.append("Mode: \(mode.mode.title) — \(mode.reasons.joined(separator: " "))")

        if let sleep = snapshot.sleepRecords.sorted(by: { $0.date > $1.date }).first {
            lines.append("Last night's sleep: \(Format.minutes(sleep.minutes)) (target \(Format.minutes(snapshot.preferences.sleep.targetMinutes)))")
        }

        if let plan = snapshot.plan(for: now, clock: clock) {
            lines.append("Today's plan:")
            for block in plan.blocks.sorted(by: { $0.window.start < $1.window.start }) {
                let status = block.outcome == .planned ? "" : " [\(block.outcome.rawValue)]"
                lines.append("  \(Format.range(block.window, calendar: clock.calendar)) \(block.title)\(status)")
            }
        }

        let upcoming = snapshot.events
            .filter { !$0.isCancelled && $0.window.start > now && clock.daysBetween(now, $0.window.start) <= 3 }
            .sorted { $0.window.start < $1.window.start }
            .prefix(10)
        if !upcoming.isEmpty {
            lines.append("Fixed commitments in the next 3 days:")
            for event in upcoming {
                lines.append("  \(Format.relativeDay(event.window.start, now: now, calendar: clock.calendar)) \(Format.range(event.window, calendar: clock.calendar)) \(event.title)")
            }
        }

        let open = snapshot.openWorkItems.sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }.prefix(15)
        if !open.isEmpty {
            lines.append("Open work:")
            for item in open {
                let due = item.deadline.map { " due \(Format.relativeDay($0, now: now, calendar: clock.calendar))" } ?? ""
                lines.append("  \(item.title) — \(Format.minutes(item.rawRemainingMinutes)) left\(due) [\(item.constraints.importance.title)] id:\(item.id.uuidString.prefix(8))")
            }
        }

        let risks = RiskEngine(clock: clock).assess(snapshot: snapshot, now: now).filter { $0.level >= .medium }.prefix(5)
        if !risks.isEmpty {
            lines.append("At risk:")
            for risk in risks {
                lines.append("  \(risk.title): \(risk.level.title) — \(risk.reasons.joined(separator: "; "))")
            }
        }

        if !snapshot.activeCourses.isEmpty {
            lines.append("Courses: " + snapshot.activeCourses.map { "\($0.shortName) (id:\($0.id.uuidString.prefix(8)))" }.joined(separator: ", "))
        }

        return lines.joined(separator: "\n")
    }
}
