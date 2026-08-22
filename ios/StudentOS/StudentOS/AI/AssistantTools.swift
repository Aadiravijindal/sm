import Foundation

/// The assistant's hands.
///
/// Every tool maps onto a real `AppStore` mutation, and every mutation triggers
/// a replan — so "I'm going out 7 till 11" genuinely rebuilds the evening rather
/// than producing a paragraph about how the user might rebuild it.
enum AssistantTools {
    static func all() -> [AITool] {
        [
            AITool(
                name: "add_event",
                description: "Add something that happens at a specific time: a class, an appointment, plans with friends. Use flexibility 'fixed' for anything the user cannot move, 'soft' for social plans.",
                schema: Schema.object([
                    "title": Schema.string("What it is, as a human would name it"),
                    "start": Schema.string("ISO-8601 start time"),
                    "end": Schema.string("ISO-8601 end time"),
                    "category": Schema.string("Kind of event", enumValues: EventCategory.allCases.map(\.rawValue)),
                    "flexibility": Schema.string("How movable it is", enumValues: Flexibility.allCases.map(\.rawValue)),
                    "location": Schema.string("Where, if known"),
                    "courseID": Schema.string("Course id prefix if this belongs to a course"),
                    "notes": Schema.string("Anything else worth keeping")
                ], required: ["title", "start", "end"])
            ),
            AITool(
                name: "add_task",
                description: "Add a piece of work that needs time but not a specific slot. The scheduler will place it.",
                schema: Schema.object([
                    "title": Schema.string("What the work is"),
                    "estimatedMinutes": Schema.integer("How long the user thinks it will take"),
                    "deadline": Schema.string("ISO-8601 hard deadline, if there is one"),
                    "importance": Schema.string("How much it matters", enumValues: Importance.allCases.map { String($0.rawValue) }),
                    "demand": Schema.string("Cognitive demand", enumValues: EnergyDemand.allCases.map(\.rawValue)),
                    "category": Schema.string("Kind of work", enumValues: EventCategory.allCases.map(\.rawValue)),
                    "courseID": Schema.string("Course id prefix if this belongs to a course"),
                    "details": Schema.string("Any detail worth keeping")
                ], required: ["title"])
            ),
            AITool(
                name: "add_assignment",
                description: "Add a piece of assessed coursework with a due date. This automatically breaks it into stages and schedules them.",
                schema: Schema.object([
                    "title": Schema.string("Assignment title"),
                    "dueDate": Schema.string("ISO-8601 deadline"),
                    "estimatedMinutes": Schema.integer("Total effort estimate; omit to let the app estimate"),
                    "courseID": Schema.string("Course id prefix"),
                    "details": Schema.string("Brief or requirements"),
                    "weightPercent": Schema.number("Percentage of the module grade")
                ], required: ["title", "dueDate"])
            ),
            AITool(
                name: "add_exam",
                description: "Add an exam and build a revision programme for it.",
                schema: Schema.object([
                    "title": Schema.string("Exam title"),
                    "date": Schema.string("ISO-8601 start time"),
                    "durationMinutes": Schema.integer("How long the exam is"),
                    "courseID": Schema.string("Course id prefix"),
                    "targetHoursOfRevision": Schema.number("How many hours of revision to plan")
                ], required: ["title", "date"])
            ),
            AITool(
                name: "cancel_event",
                description: "Mark a class or commitment as cancelled, freeing the time.",
                schema: Schema.object([
                    "titleContains": Schema.string("Enough of the title to identify it"),
                    "date": Schema.string("ISO-8601 date of the occurrence")
                ], required: ["titleContains"])
            ),
            AITool(
                name: "complete_task",
                description: "Mark work as finished.",
                schema: Schema.object([
                    "titleContains": Schema.string("Enough of the title to identify it")
                ], required: ["titleContains"])
            ),
            AITool(
                name: "log_work",
                description: "Record that the user actually spent time on something. This is how the app learns their real pace.",
                schema: Schema.object([
                    "titleContains": Schema.string("Which piece of work"),
                    "minutes": Schema.integer("How many minutes they actually spent"),
                    "quality": Schema.number("0 to 1, how well it went, if they said")
                ], required: ["titleContains", "minutes"])
            ),
            AITool(
                name: "log_sleep",
                description: "Record how long the user slept. Sleep is a scheduling constraint, so this changes the plan.",
                schema: Schema.object([
                    "minutes": Schema.integer("Minutes slept")
                ], required: ["minutes"])
            ),
            AITool(
                name: "recover_day",
                description: "The user's day fell apart. Rebuild the rest of it from now, without moralising.",
                schema: Schema.object([
                    "situation": Schema.string("What happened", enumValues: RecoveryPlanner.Situation.allCases.map(\.rawValue)),
                    "lostUntil": Schema.string("ISO-8601 time the lost period ended, if known"),
                    "note": Schema.string("The user's own words")
                ], required: ["situation"])
            ),
            AITool(
                name: "set_mode",
                description: "Switch the scheduler's optimisation strategy.",
                schema: Schema.object([
                    "mode": Schema.string("Which mode", enumValues: DayMode.allCases.map(\.rawValue)),
                    "untilEndOfDay": Schema.boolean("Whether this expires tonight")
                ], required: ["mode"])
            ),
            AITool(
                name: "replan",
                description: "Rebuild the schedule now. Use after several changes, or when the user simply asks you to sort out their day.",
                schema: Schema.object([
                    "horizonDays": Schema.integer("How many days forward to rebuild, default 7")
                ])
            ),
            AITool(
                name: "query_schedule",
                description: "Read the user's schedule, workload, risks or free time. Always use this rather than guessing.",
                schema: Schema.object([
                    "question": Schema.string("What you need to know", enumValues: [
                        "today", "tomorrow", "week", "due", "risks", "free_time", "backlog", "insights", "next_free_slot"
                    ]),
                    "days": Schema.integer("Horizon in days where relevant")
                ], required: ["question"])
            ),
            AITool(
                name: "suggest_now",
                description: "Work out the best use of a specific amount of free time right now.",
                schema: Schema.object([
                    "availableMinutes": Schema.integer("How many minutes the user has")
                ], required: ["availableMinutes"])
            ),
            AITool(
                name: "protect_time",
                description: "Reserve time the scheduler must not fill — a nap, a gap, deliberate downtime.",
                schema: Schema.object([
                    "start": Schema.string("ISO-8601 start"),
                    "end": Schema.string("ISO-8601 end"),
                    "reason": Schema.string("What it is for")
                ], required: ["start", "end"])
            ),
            AITool(
                name: "explain_struggle",
                description: "Diagnose why a topic is hard for this user, using their knowledge graph and prerequisites.",
                schema: Schema.object([
                    "topic": Schema.string("The concept they are struggling with")
                ], required: ["topic"])
            ),
            AITool(
                name: "search_lectures",
                description: "Search the user's own lecture transcripts and notes.",
                schema: Schema.object([
                    "query": Schema.string("What to look for"),
                    "courseID": Schema.string("Restrict to a course id prefix")
                ], required: ["query"])
            )
        ]
    }
}
