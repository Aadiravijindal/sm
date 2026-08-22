import Foundation

/// Executes assistant tool calls against the real store.
@MainActor
struct ToolExecutor {
    let store: AppStore

    struct Execution {
        var summary: String
        var detail: String
        var isError: Bool = false
        /// Human-readable label shown as an "action taken" chip.
        var actionLabel: String?
    }

    func execute(_ call: AIToolCall) -> Execution {
        switch call.name {
        case "add_event": return addEvent(call.arguments)
        case "add_task": return addTask(call.arguments)
        case "add_assignment": return addAssignment(call.arguments)
        case "add_exam": return addExam(call.arguments)
        case "cancel_event": return cancelEvent(call.arguments)
        case "complete_task": return completeTask(call.arguments)
        case "log_work": return logWork(call.arguments)
        case "log_sleep": return logSleep(call.arguments)
        case "recover_day": return recoverDay(call.arguments)
        case "set_mode": return setMode(call.arguments)
        case "replan": return replan(call.arguments)
        case "query_schedule": return query(call.arguments)
        case "suggest_now": return suggestNow(call.arguments)
        case "protect_time": return protectTime(call.arguments)
        case "explain_struggle": return explainStruggle(call.arguments)
        case "search_lectures": return searchLectures(call.arguments)
        default:
            return Execution(summary: "Unknown tool", detail: "No tool named \(call.name).", isError: true)
        }
    }

    // MARK: - Mutations

    private func addEvent(_ args: JSONValue) -> Execution {
        guard let title = args["title"]?.stringValue,
              let start = args["start"]?.dateValue,
              let end = args["end"]?.dateValue, end > start else {
            return .init(summary: "Could not add the event", detail: "A title, start and end are required.", isError: true)
        }
        let category = EventCategory(rawValue: args["category"]?.stringValue ?? "") ?? .appointment
        let flexibility = Flexibility(rawValue: args["flexibility"]?.stringValue ?? "") ?? (category == .social ? .soft : .fixed)

        var constraints = ConstraintSet.fixed(demand: category.defaultDemand)
        constraints.flexibility = flexibility
        if let location = args["location"]?.stringValue, !location.isEmpty {
            constraints.location = PlaceRef(name: location)
        }

        let event = ScheduledEvent(
            title: title,
            notes: args["notes"]?.stringValue ?? "",
            category: category,
            window: TimeWindow(start: start, end: end),
            constraints: constraints,
            courseID: resolveCourse(args["courseID"]?.stringValue)
        )
        store.addEvent(event)

        let displaced = store.lastReplanChanges.filter { $0.kind == .moved || $0.kind == .removed }
        var detail = "Added \(title), \(Format.range(event.window, calendar: store.clock.calendar)) on \(Format.relativeDay(start, now: store.now, calendar: store.clock.calendar))."
        if !displaced.isEmpty {
            detail += " Knock-on: " + displaced.prefix(4).map { "\($0.title) — \($0.detail.lowercased())" }.joined(separator: "; ") + "."
        } else {
            detail += " Nothing else had to move."
        }
        return .init(summary: "Added \(title)", detail: detail, actionLabel: "Added \(title)")
    }

    private func addTask(_ args: JSONValue) -> Execution {
        guard let title = args["title"]?.stringValue else {
            return .init(summary: "Could not add the task", detail: "A title is required.", isError: true)
        }
        var constraints = ConstraintSet()
        constraints.deadline = args["deadline"]?.dateValue
        if let raw = args["importance"]?.intValue, let importance = Importance(rawValue: raw) {
            constraints.importance = importance
        }
        let category = EventCategory(rawValue: args["category"]?.stringValue ?? "") ?? .study
        constraints.demand = EnergyDemand(rawValue: args["demand"]?.stringValue ?? "") ?? category.defaultDemand

        let item = WorkItem(
            title: title,
            details: args["details"]?.stringValue ?? "",
            category: category,
            constraints: constraints,
            estimatedMinutes: args["estimatedMinutes"]?.intValue ?? 60,
            courseID: resolveCourse(args["courseID"]?.stringValue),
            createdAt: store.now
        )
        store.addWorkItem(item)

        let scheduled = store.todayPlan?.blocks.filter { $0.workItemID == item.id }.reduce(0) { $0 + $1.minutes } ?? 0
        let detail = scheduled > 0
            ? "Added \(title) (\(Format.minutes(item.estimatedMinutes))). \(Format.minutes(scheduled)) of it is scheduled today."
            : "Added \(title) (\(Format.minutes(item.estimatedMinutes))). It's queued — nothing today was urgent enough to displace."
        return .init(summary: "Added \(title)", detail: detail, actionLabel: "Added \(title)")
    }

    private func addAssignment(_ args: JSONValue) -> Execution {
        guard let title = args["title"]?.stringValue, let due = args["dueDate"]?.dateValue else {
            return .init(summary: "Could not add the assignment", detail: "A title and due date are required.", isError: true)
        }
        let assignment = Assignment(
            courseID: resolveCourse(args["courseID"]?.stringValue),
            title: title,
            details: args["details"]?.stringValue ?? "",
            dueDate: due,
            weightPercent: args["weightPercent"]?.doubleValue,
            estimatedMinutes: args["estimatedMinutes"]?.intValue ?? 240,
            createdAt: store.now
        )
        let stages = store.addAssignment(assignment)
        let detail = """
        Added \(title), due \(Format.relativeDay(due, now: store.now, calendar: store.clock.calendar)). \
        Broken into \(stages.count) stages totalling \(Format.minutes(stages.reduce(0) { $0 + $1.estimatedMinutes })): \
        \(stages.prefix(4).map { $0.title.components(separatedBy: " — ").last ?? $0.title }.joined(separator: ", "))…
        """
        return .init(summary: "Added \(title)", detail: detail, actionLabel: "Planned \(title)")
    }

    private func addExam(_ args: JSONValue) -> Execution {
        guard let title = args["title"]?.stringValue, let date = args["date"]?.dateValue else {
            return .init(summary: "Could not add the exam", detail: "A title and date are required.", isError: true)
        }
        var exam = Exam(
            courseID: resolveCourse(args["courseID"]?.stringValue),
            title: title,
            date: date,
            durationMinutes: args["durationMinutes"]?.intValue ?? 120
        )
        if let hours = args["targetHoursOfRevision"]?.doubleValue { exam.targetHoursOfRevision = hours }
        let items = store.addExam(exam)
        let days = store.clock.daysBetween(store.now, date)
        let detail = items.isEmpty
            ? "Added \(title) in \(days) days."
            : "Added \(title) in \(days) days, and built a \(Format.minutes(items.reduce(0) { $0 + $1.estimatedMinutes })) revision programme across \(items.count) topics, weakest first."
        return .init(summary: "Added \(title)", detail: detail, actionLabel: "Planned revision for \(title)")
    }

    private func cancelEvent(_ args: JSONValue) -> Execution {
        guard let needle = args["titleContains"]?.stringValue else {
            return .init(summary: "Which event?", detail: "A title fragment is required.", isError: true)
        }
        let date = args["date"]?.dateValue
        let matches = store.snapshot.events.filter { event in
            guard event.title.localizedCaseInsensitiveContains(needle), !event.isCancelled else { return false }
            if let date { return store.clock.isSameDay(event.window.start, date) }
            return event.window.end > store.now
        }.sorted { $0.window.start < $1.window.start }

        guard let event = matches.first else {
            return .init(summary: "Not found", detail: "No upcoming event matching \"\(needle)\".", isError: true)
        }
        store.cancelEvent(event.id)
        let freed = event.window.minutes
        let filled = store.todayPlan?.blocks.filter { $0.window.overlaps(event.window) }.reduce(0) { $0 + $1.minutes } ?? 0
        return .init(
            summary: "Cancelled \(event.title)",
            detail: "Cancelled \(event.title). \(Format.minutes(freed)) freed\(filled > 0 ? ", \(Format.minutes(filled)) of it reused" : "").",
            actionLabel: "Cancelled \(event.title)"
        )
    }

    private func completeTask(_ args: JSONValue) -> Execution {
        guard let needle = args["titleContains"]?.stringValue,
              let item = findWorkItem(needle) else {
            return .init(summary: "Not found", detail: "No open work matching that.", isError: true)
        }
        store.completeWorkItem(item.id)
        return .init(summary: "Marked \(item.title) done", detail: "\(item.title) is done. The rest of the week has been reflowed.", actionLabel: "Completed \(item.title)")
    }

    private func logWork(_ args: JSONValue) -> Execution {
        guard let needle = args["titleContains"]?.stringValue,
              let minutes = args["minutes"]?.intValue,
              let item = findWorkItem(needle) else {
            return .init(summary: "Not found", detail: "No open work matching that.", isError: true)
        }
        store.logWork(workItemID: item.id, minutes: minutes, quality: args["quality"]?.doubleValue)
        let remaining = store.snapshot.workItem(item.id)?.rawRemainingMinutes ?? 0
        return .init(
            summary: "Logged \(Format.minutes(minutes))",
            detail: "Logged \(Format.minutes(minutes)) on \(item.title). \(remaining > 0 ? "\(Format.minutes(remaining)) left." : "That covers the estimate.")",
            actionLabel: "Logged \(Format.minutes(minutes))"
        )
    }

    private func logSleep(_ args: JSONValue) -> Execution {
        guard let minutes = args["minutes"]?.intValue, minutes > 0 else {
            return .init(summary: "How long?", detail: "Minutes are required.", isError: true)
        }
        store.logSleep(minutes: minutes)
        let debt = store.snapshot.preferences.sleep.debtMinutes(records: store.snapshot.sleepRecords, now: store.now, clock: store.clock)
        return .init(
            summary: "Sleep logged",
            detail: "Logged \(Format.minutes(minutes)). Rolling sleep debt is \(Format.minutes(debt)). The day has been rebuilt around it.",
            actionLabel: "Logged sleep"
        )
    }

    private func recoverDay(_ args: JSONValue) -> Execution {
        let situation = RecoveryPlanner.Situation(rawValue: args["situation"]?.stringValue ?? "") ?? .lostHours
        let recovery = store.recover(
            situation: situation,
            note: args["note"]?.stringValue ?? "",
            lostUntil: args["lostUntil"]?.dateValue
        )
        let detail = ([recovery.message] + recovery.bullets.map { "• \($0)" }).joined(separator: "\n")
        return .init(summary: recovery.message, detail: detail, actionLabel: "Rebuilt today")
    }

    private func setMode(_ args: JSONValue) -> Execution {
        guard let mode = DayMode(rawValue: args["mode"]?.stringValue ?? "") else {
            return .init(summary: "Unknown mode", detail: "Not a valid mode.", isError: true)
        }
        store.setMode(mode)
        return .init(summary: "\(mode.title) on", detail: "Switched to \(mode.title). \(mode.blurb)", actionLabel: "\(mode.title)")
    }

    private func replan(_ args: JSONValue) -> Execution {
        store.replan(reason: "assistant")
        let changes = store.lastReplanChanges
        let detail = changes.isEmpty
            ? "Rebuilt the schedule. Nothing needed to move."
            : "Rebuilt the schedule:\n" + changes.prefix(6).map { "• \($0.title) — \($0.detail.lowercased())" }.joined(separator: "\n")
        return .init(summary: "Replanned", detail: detail, actionLabel: "Replanned")
    }

    private func protectTime(_ args: JSONValue) -> Execution {
        guard let start = args["start"]?.dateValue, let end = args["end"]?.dateValue, end > start else {
            return .init(summary: "Could not protect that", detail: "A start and end are required.", isError: true)
        }
        let event = ScheduledEvent(
            title: args["reason"]?.stringValue ?? "Protected time",
            category: .buffer,
            window: TimeWindow(start: start, end: end),
            constraints: .fixed(importance: .normal, demand: .rest)
        )
        store.addEvent(event)
        return .init(
            summary: "Protected",
            detail: "\(Format.range(event.window, calendar: store.clock.calendar)) is now off limits to the scheduler.",
            actionLabel: "Protected time"
        )
    }

    // MARK: - Queries

    private func query(_ args: JSONValue) -> Execution {
        let question = args["question"]?.stringValue ?? "today"
        let days = args["days"]?.intValue ?? 7
        let clock = store.clock
        let now = store.now

        switch question {
        case "today", "tomorrow":
            let day = question == "today" ? now : clock.adding(days: 1, to: now)
            guard let plan = store.snapshot.plan(for: day, clock: clock) else {
                return .init(summary: "No plan", detail: "Nothing planned for \(question).")
            }
            let lines = plan.blocks.sorted { $0.window.start < $1.window.start }.map {
                "\(Format.range($0.window, calendar: clock.calendar)) \($0.title)\($0.outcome == .planned ? "" : " [\($0.outcome.rawValue)]")"
            }
            return .init(summary: plan.summary, detail: ([plan.summary] + lines).joined(separator: "\n"))

        case "week":
            return .init(summary: "Week", detail: store.weekPressure())

        case "due":
            let items = store.snapshot.upcomingDeadlines(from: now, within: days, clock: clock)
            guard !items.isEmpty else { return .init(summary: "Nothing due", detail: "Nothing due in the next \(days) days.") }
            let lines = items.map {
                "\($0.title) — due \(Format.relativeDay($0.deadline ?? now, now: now, calendar: clock.calendar)), \(Format.minutes($0.rawRemainingMinutes)) left"
            }
            return .init(summary: "\(items.count) due in \(days) days", detail: lines.joined(separator: "\n"))

        case "risks":
            let risks = store.riskAssessments().filter { $0.level >= .medium }
            guard !risks.isEmpty else { return .init(summary: "Nothing at risk", detail: "Everything with a deadline is currently covered.") }
            let lines = risks.map { "\($0.title): \($0.level.title). \($0.reasons.joined(separator: "; ")). \($0.recommendation ?? "")" }
            return .init(summary: "\(risks.count) at risk", detail: lines.joined(separator: "\n"))

        case "free_time", "next_free_slot":
            let horizon = TimeWindow(start: now, end: clock.endOfDay(clock.adding(days: max(0, days - 1), to: now)))
            let context = PlanningContext(snapshot: store.snapshot, clock: clock, now: now, horizon: horizon)
            let windows = context.freeWindows()
            guard !windows.isEmpty else { return .init(summary: "No free time", detail: "No free time in that horizon.") }
            if question == "next_free_slot", let next = windows.first {
                return .init(summary: "Next free slot", detail: "\(Format.relativeDay(next.start, now: now, calendar: clock.calendar)) \(Format.range(next, calendar: clock.calendar)) — \(Format.minutes(next.minutes)).")
            }
            let lines = windows.prefix(12).map {
                "\(Format.relativeDay($0.start, now: now, calendar: clock.calendar)) \(Format.range($0, calendar: clock.calendar)) (\(Format.minutes($0.minutes)))"
            }
            return .init(summary: "\(Format.minutes(windows.totalMinutes)) free", detail: lines.joined(separator: "\n"))

        case "backlog":
            let plan = store.catchUpPlan()
            let lines = plan.allocations.map {
                "\(Format.relativeDay($0.date, now: now, calendar: clock.calendar)): +\(Format.minutes($0.minutes))"
            }
            return .init(summary: plan.message, detail: ([plan.message] + lines + plan.caveats).joined(separator: "\n"))

        case "insights":
            let insights = store.insights()
            guard !insights.isEmpty else { return .init(summary: "Not enough data yet", detail: "There isn't enough history to say anything honest yet.") }
            return .init(summary: "\(insights.count) patterns", detail: insights.map { "• \($0.text)" }.joined(separator: "\n"))

        default:
            return .init(summary: "Unknown query", detail: "No such question.", isError: true)
        }
    }

    private func suggestNow(_ args: JSONValue) -> Execution {
        let minutes = args["availableMinutes"]?.intValue ?? 60
        let suggestions = store.suggestions(forMinutes: minutes)
        guard let best = suggestions.first else {
            return .init(summary: "Nothing pressing", detail: "Nothing needs doing in that window.")
        }
        var lines = ["Best: \(best.title) (\(Format.minutes(best.estimatedMinutes))) — \(best.reasons.prefix(3).joined(separator: " "))"]
        for other in suggestions.dropFirst().prefix(3) {
            lines.append("Or: \(other.title) — \(Format.minutes(other.estimatedMinutes))")
        }
        return .init(summary: best.title, detail: lines.joined(separator: "\n"))
    }

    private func explainStruggle(_ args: JSONValue) -> Execution {
        guard let topic = args["topic"]?.stringValue,
              let concept = store.snapshot.knowledge.concept(named: topic) else {
            return .init(summary: "Unknown topic", detail: "That topic isn't in your knowledge map yet — record or add the lecture first.", isError: true)
        }
        guard let diagnosis = KnowledgeGraphBuilder(clock: store.clock).diagnose(
            conceptID: concept.id, graph: store.snapshot.knowledge, now: store.now
        ) else {
            return .init(summary: "No diagnosis", detail: "Not enough evidence yet.", isError: true)
        }
        var lines = [diagnosis.explanation]
        lines.append("Mastery estimate: \(Int(diagnosis.concept.decayedMastery(now: store.now) * 100))%.")
        for weak in diagnosis.weakFoundations.prefix(3) {
            lines.append("• \(weak.name) — \(Int(weak.decayedMastery(now: store.now) * 100))%")
        }
        return .init(summary: diagnosis.explanation, detail: lines.joined(separator: "\n"))
    }

    private func searchLectures(_ args: JSONValue) -> Execution {
        guard let query = args["query"]?.stringValue, !query.isEmpty else {
            return .init(summary: "Nothing to search for", detail: "A query is required.", isError: true)
        }
        let courseID = resolveCourse(args["courseID"]?.stringValue)
        var results: [String] = []
        for lecture in store.snapshot.lectures.sorted(by: { $0.date > $1.date }) {
            if let courseID, lecture.courseID != courseID { continue }
            var hits: [String] = []
            if let notes = lecture.notes {
                if notes.summary.localizedCaseInsensitiveContains(query) { hits.append(notes.summary) }
                hits.append(contentsOf: notes.keyPoints.map(\.text).filter { $0.localizedCaseInsensitiveContains(query) })
            }
            hits.append(contentsOf: (lecture.transcript?.search(query) ?? []).prefix(2).map(\.text))
            guard !hits.isEmpty else { continue }
            results.append("\(lecture.title) (\(Format.dayLabel(lecture.date, calendar: store.clock.calendar))): \(hits.prefix(2).joined(separator: " … "))")
            if results.count >= 6 { break }
        }
        guard !results.isEmpty else {
            return .init(summary: "No matches", detail: "Nothing in your lectures mentions \"\(query)\".")
        }
        return .init(summary: "\(results.count) matches", detail: results.joined(separator: "\n"))
    }

    // MARK: - Resolution helpers

    private func resolveCourse(_ raw: String?) -> UUID? {
        guard let raw, !raw.isEmpty else { return nil }
        if let uuid = UUID(uuidString: raw) { return uuid }
        return store.snapshot.courses.first {
            $0.id.uuidString.lowercased().hasPrefix(raw.lowercased())
                || $0.code.localizedCaseInsensitiveCompare(raw) == .orderedSame
                || $0.title.localizedCaseInsensitiveContains(raw)
        }?.id
    }

    private func findWorkItem(_ needle: String) -> WorkItem? {
        let open = store.snapshot.workItems.filter(\.isOpen)
        if let exact = open.first(where: { $0.title.localizedCaseInsensitiveCompare(needle) == .orderedSame }) { return exact }
        if let contains = open.first(where: { $0.title.localizedCaseInsensitiveContains(needle) }) { return contains }
        return open.first { item in
            needle.localizedCaseInsensitiveContains(item.title)
        }
    }
}
