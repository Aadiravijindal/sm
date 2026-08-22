import XCTest
@testable import StudentOS

final class DateParsingTests: XCTestCase {
    private let now = Fixtures.monday  // Monday 1 Sep 2025, 08:00 UTC
    private var clock: AppClock { Fixtures.clock(now) }
    private var parser: DateExpressionParser { DateExpressionParser(clock: clock) }

    func testWeekdayWithTime() {
        guard let window = parser.parse("dentist friday at 4", now: now).first else {
            return XCTFail("Nothing parsed")
        }
        XCTAssertEqual(clock.weekday(window.start), 5)
        XCTAssertEqual(clock.minutesSinceMidnight(window.start), 16 * 60)
    }

    func testTomorrowEvening() {
        guard let window = parser.parse("friend coming over tomorrow evening", now: now).first else {
            return XCTFail("Nothing parsed")
        }
        XCTAssertEqual(clock.daysBetween(now, window.start), 1)
        XCTAssertGreaterThanOrEqual(clock.minutesSinceMidnight(window.start), 17 * 60)
    }

    func testExplicitRange() {
        guard let window = parser.parse("going out 7-11", now: now).first else {
            return XCTFail("Nothing parsed")
        }
        XCTAssertEqual(clock.minutesSinceMidnight(window.start), 19 * 60)
        XCTAssertEqual(window.minutes, 240)
    }

    func testFromToRange() {
        guard let window = parser.parse("lab from 2 to 4 tomorrow", now: now).first else {
            return XCTFail("Nothing parsed")
        }
        XCTAssertEqual(window.minutes, 120)
    }

    func testExplicitDate() {
        guard let window = parser.parse("cs project due september 4", now: now).first else {
            return XCTFail("Nothing parsed")
        }
        XCTAssertEqual(clock.calendar.component(.month, from: window.start), 9)
        XCTAssertEqual(clock.calendar.component(.day, from: window.start), 4)
    }

    func testRelativeOffset() {
        guard let window = parser.parse("call in 2 hours", now: now).first else {
            return XCTFail("Nothing parsed")
        }
        XCTAssertEqual(window.start.timeIntervalSince(now), 7200, accuracy: 120)
    }
}

final class IntentParsingTests: XCTestCase {
    private let now = Fixtures.monday
    private var parser: NaturalLanguageParser { NaturalLanguageParser(clock: Fixtures.clock(now)) }

    func testRecoveryPhrases() {
        for phrase in ["I slept until 1 and haven't done anything", "my day went to shit", "I've lost the morning"] {
            XCTAssertEqual(parser.parse(phrase, now: now).intent, .recovery, "Failed on: \(phrase)")
        }
    }

    func testExhaustionMapsToTheRightSituation() {
        let parsed = parser.parse("I'm completely exhausted, my day went to shit", now: now)
        XCTAssertEqual(parsed.intent, .recovery)
        XCTAssertEqual(parsed.arguments["situation"]?.stringValue, RecoveryPlanner.Situation.exhausted.rawValue)
    }

    func testWhatShouldIDoWithAvailableTime() {
        let parsed = parser.parse("I only have 40 minutes. What should I do?", now: now)
        XCTAssertEqual(parsed.intent, .whatNow)
        XCTAssertEqual(parsed.arguments["availableMinutes"]?.intValue, 40)
    }

    func testSocialPlansBecomeSoftCommitments() {
        let parsed = parser.parse("going out with friends 7-11", now: now)
        XCTAssertEqual(parsed.intent, .blockOutTime)
        XCTAssertEqual(parsed.arguments["flexibility"]?.stringValue, Flexibility.soft.rawValue)
        XCTAssertNotNil(parsed.arguments["start"]?.dateValue)
        XCTAssertNotNil(parsed.arguments["end"]?.dateValue)
    }

    func testAppointmentBecomesAnEvent() {
        let parsed = parser.parse("I have a dentist appointment Friday at 4", now: now)
        XCTAssertEqual(parsed.intent, .addEvent)
        XCTAssertEqual(parsed.arguments["title"]?.stringValue?.lowercased(), "dentist appointment")
        XCTAssertNotNil(parsed.arguments["start"]?.dateValue)
    }

    func testAssignmentWithDeadline() {
        let parsed = parser.parse("CS project due September 4", now: now)
        XCTAssertEqual(parsed.intent, .addAssignment)
        XCTAssertNotNil(parsed.arguments["dueDate"]?.dateValue)
    }

    func testSleepLogging() {
        let parsed = parser.parse("I slept 5 hours", now: now)
        XCTAssertEqual(parsed.intent, .logSleep)
        XCTAssertEqual(parsed.arguments["minutes"]?.intValue, 300)
    }

    func testWhatsDue() {
        XCTAssertEqual(parser.parse("what am I behind on", now: now).intent, .whatsDue)
        XCTAssertEqual(parser.parse("show me everything due in the next 7 days", now: now).intent, .whatsDue)
    }

    func testDurationParsing() {
        XCTAssertEqual(parser.durationMinutes(in: "about 2 hours"), 120)
        XCTAssertEqual(parser.durationMinutes(in: "90 minutes"), 90)
        XCTAssertEqual(parser.durationMinutes(in: "half an hour"), 30)
        XCTAssertEqual(parser.durationMinutes(in: "an hour and a half"), 90)
    }

    func testAgentRouting() {
        XCTAssertEqual(Agent.route("I slept until 1", parsedIntent: .recovery), .life)
        XCTAssertEqual(Agent.route("dentist friday", parsedIntent: .addEvent), .scheduler)
        XCTAssertEqual(Agent.route("plan my exam prep", parsedIntent: .addExam), .planner)
        XCTAssertEqual(Agent.route("quiz me", parsedIntent: .quiz), .tutor)
    }
}

final class ICSImportTests: XCTestCase {
    private let now = Fixtures.monday
    private var clock: AppClock { Fixtures.clock(now) }

    private let sample = """
    BEGIN:VCALENDAR
    VERSION:2.0
    BEGIN:VEVENT
    UID:1@uni
    SUMMARY:CS2040 Databases Lecture
    DTSTART:20250901T100000Z
    DTEND:20250901T110000Z
    LOCATION:Room CS-3
    END:VEVENT
    BEGIN:VEVENT
    UID:2@uni
    SUMMARY:CS2040 Databases Lecture
    DTSTART:20250908T100000Z
    DTEND:20250908T110000Z
    LOCATION:Room CS-3
    END:VEVENT
    BEGIN:VEVENT
    UID:3@uni
    SUMMARY:CS2040 Databases Lecture
    DTSTART:20250915T100000Z
    DTEND:20250915T110000Z
    LOCATION:Room CS-3
    END:VEVENT
    BEGIN:VEVENT
    UID:4@uni
    SUMMARY:MATH201 Exam
    DTSTART:20251020T090000Z
    DTEND:20251020T113000Z
    END:VEVENT
    END:VCALENDAR
    """

    func testRepeatingClassesCollapseIntoASeries() {
        let result = TimetableImporter(clock: clock).importICS(sample, existingCourses: [])
        XCTAssertEqual(result.series.count, 1)
        XCTAssertEqual(result.series.first?.rule.durationMinutes, 60)
        XCTAssertEqual(result.events.count, 1, "The exam is a one-off")
    }

    func testCourseCodesAreDetected() {
        let result = TimetableImporter(clock: clock).importICS(sample, existingCourses: [])
        XCTAssertTrue(result.courses.contains { $0.code == "CS2040" })
        XCTAssertTrue(result.courses.contains { $0.code == "MATH201" })
    }

    func testExamsAreClassifiedAsExams() {
        let result = TimetableImporter(clock: clock).importICS(sample, existingCourses: [])
        XCTAssertEqual(result.events.first?.category, .exam)
    }

    func testSeriesMaterialisesStableOccurrences() {
        let result = TimetableImporter(clock: clock).importICS(sample, existingCourses: [])
        guard let series = result.series.first else { return XCTFail("No series") }
        let range = TimeWindow(start: now, end: clock.adding(days: 21, to: now))
        let first = series.materialise(in: range, clock: clock)
        let second = series.materialise(in: range, clock: clock)
        XCTAssertEqual(first.map(\.id), second.map(\.id), "Occurrence identity must be stable across regeneration")
        XCTAssertGreaterThanOrEqual(first.count, 2)
    }
}

final class PersistenceTests: XCTestCase {
    func testSnapshotRoundTripsThroughJSON() throws {
        var snapshot = Fixtures.snapshot()
        snapshot.courses = [Course(code: "CS101", title: "Programming")]
        snapshot.workItems = [Fixtures.task("Something", minutes: 45, deadlineHoursFromNow: 10)]
        snapshot.knowledge.upsert(Concept(name: "Recursion"))

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(snapshot)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let restored = try decoder.decode(AppSnapshot.self, from: data)

        XCTAssertEqual(restored.courses.first?.code, "CS101")
        XCTAssertEqual(restored.workItems.first?.title, "Something")
        XCTAssertEqual(restored.knowledge.concepts.count, 1)
    }

    func testScheduleBlockSubjectEncodesAssociatedValues() throws {
        let id = UUID()
        let block = ScheduleBlock(
            window: TimeWindow(start: Fixtures.monday, minutes: 30),
            subject: .work(id),
            title: "Work",
            category: .study,
            demand: .deep,
            flexibility: .flexible,
            importance: .high
        )
        let data = try JSONEncoder().encode(block)
        let restored = try JSONDecoder().decode(ScheduleBlock.self, from: data)
        XCTAssertEqual(restored.workItemID, id)
    }
}

final class LocalAnalyserTests: XCTestCase {
    func testEmphasisAndActionsAreExtracted() {
        let transcript = Transcript(segments: [
            .init(start: 0, end: 20, text: "Today we are covering normalisation and functional dependencies."),
            .init(start: 20, end: 40, text: "A functional dependency is a constraint between two sets of attributes."),
            .init(start: 40, end: 60, text: "You should definitely understand third normal form before the midterm."),
            .init(start: 60, end: 80, text: "Read chapter four before next lecture."),
            .init(start: 80, end: 100, text: "What is the difference between second and third normal form?")
        ])
        let notes = LocalLectureAnalyser().analyse(transcript: transcript, courseTitle: "Databases", attachments: [])

        XCTAssertFalse(notes.summary.isEmpty)
        XCTAssertTrue(notes.professorEmphasis.contains { $0.quote.contains("third normal form") })
        XCTAssertTrue(notes.actionItems.contains { $0.lowercased().contains("read chapter") })
        XCTAssertTrue(notes.openQuestions.contains { $0.question.hasSuffix("?") })
        XCTAssertGreaterThan(notes.suggestedRevisionMinutes, 0)
    }
}
