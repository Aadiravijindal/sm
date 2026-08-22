import Foundation

/// The always-available provider.
///
/// It has no model behind it. It parses intent deterministically, calls the same
/// tools the cloud model would, and writes its reply from the tool results. The
/// point is that with cloud processing off, or with no network, the assistant
/// still *does the thing* rather than apologising.
struct OnDeviceProvider: AIProvider {
    let identifier = "on-device"
    var isAvailable: Bool { true }

    let clock: AppClock
    let now: @Sendable () -> Date

    func complete(_ request: AIRequest) async throws -> AIResponse {
        guard let last = request.messages.last(where: { $0.role == .user }) else {
            return AIResponse(text: "What's happened?", model: identifier)
        }

        // A second pass with tool results present means "now write the reply".
        if let results = request.messages.last?.toolResults, !results.isEmpty {
            let text = results.map(\.content).joined(separator: "\n\n")
            return AIResponse(text: text, model: identifier, stopReason: "end_turn")
        }

        let parsed = NaturalLanguageParser(clock: clock).parse(last.text, now: now())
        let available = Set(request.tools.map(\.name))

        func call(_ name: String, _ args: JSONValue) -> AIResponse {
            guard available.contains(name) else {
                return AIResponse(text: Self.cannotHelp(parsed: parsed), model: identifier)
            }
            return AIResponse(
                text: "",
                toolCalls: [AIToolCall(id: UUID().uuidString, name: name, arguments: args)],
                model: identifier,
                stopReason: "tool_use"
            )
        }

        switch parsed.intent {
        case .recovery:
            return call("recover_day", parsed.arguments)
        case .whatNow:
            let minutes = parsed.arguments["availableMinutes"]?.intValue ?? 60
            return call("suggest_now", .object(["availableMinutes": .integer(minutes)]))
        case .whatsDue:
            return call("query_schedule", .object([
                "question": .string("due"),
                "days": .integer(parsed.arguments["days"]?.intValue ?? 7)
            ]))
        case .summariseWeek:
            return call("query_schedule", .object(["question": .string("week")]))
        case .addEvent, .blockOutTime:
            if parsed.arguments["needsDuration"]?.boolValue == true {
                return AIResponse(text: "How long should I reserve?", model: identifier)
            }
            return call("add_event", parsed.arguments)
        case .addTask:
            return call("add_task", parsed.arguments)
        case .addAssignment:
            return call("add_assignment", parsed.arguments)
        case .addExam:
            return call("add_exam", parsed.arguments)
        case .setMode:
            return call("set_mode", parsed.arguments)
        case .logSleep:
            return call("log_sleep", parsed.arguments)
        case .complete:
            return call("complete_task", .object(["titleContains": parsed.arguments["title"] ?? .string("")]))
        case .explain:
            return call("explain_struggle", .object(["topic": parsed.arguments["topic"] ?? .string("")]))
        case .quiz:
            return AIResponse(
                text: "Open Learn › Quiz to start a session. On-device, I build questions from your own lecture notes.",
                model: identifier
            )
        case .reschedule:
            return call("replan", .object([:]))
        case .unknown:
            return AIResponse(text: Self.cannotHelp(parsed: parsed), model: identifier)
        }
    }

    private static func cannotHelp(parsed: NaturalLanguageParser.Parsed) -> String {
        """
        I'm running on-device, so I only understand direct instructions — things like \
        "dentist Friday at 4", "I slept 5 hours", "essay due next Thursday, about 6 hours", \
        "going out 7 till 11", or "I only have 40 minutes". \
        Turn on cloud processing in Settings if you want free-form conversation.
        """
    }
}
