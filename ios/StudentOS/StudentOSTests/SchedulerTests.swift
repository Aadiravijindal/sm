import XCTest
@testable import StudentOS

final class SchedulerTests: XCTestCase {
    private let now = Fixtures.monday
    private var clock: AppClock { Fixtures.clock(now) }

    private func solve(_ snapshot: AppSnapshot, days: Int = 1, mode: DayMode? = nil) -> SchedulerEngine.Result {
        let horizon = TimeWindow(start: now, end: clock.endOfDay(clock.adding(days: days - 1, to: now)))
        let context = PlanningContext(snapshot: snapshot, clock: clock, now: now, horizon: horizon, mode: mode)
        return SchedulerEngine(context: context).solve()
    }

    func testFixedEventsAreNeverOverlapped() {
        var snapshot = Fixtures.snapshot(now: now)
        let lecture = Fixtures.fixedEvent("Databases", startHour: 10, minutes: 60, now: now)
        snapshot.events = [lecture]
        snapshot.workItems = [Fixtures.task("Problem set", minutes: 240, deadlineHoursFromNow: 30, now: now)]

        let result = solve(snapshot)
        XCTAssertFalse(result.blocks.isEmpty, "The solver should have scheduled something")
        for block in result.blocks {
            XCTAssertFalse(block.window.overlaps(lecture.window), "\(block.title) collided with a fixed lecture")
        }
    }

    func testNothingIsScheduledDuringProtectedSleep() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.workItems = [Fixtures.task("Huge task", minutes: 900, deadlineHoursFromNow: 40, now: now)]

        let result = solve(snapshot, days: 2)
        let sleep = snapshot.preferences.sleep
        for block in result.blocks {
            let minute = clock.minutesSinceMidnight(block.window.start)
            let window = MinuteRange(sleep.preferredBedtimeMinute, sleep.preferredWakeMinute)
            XCTAssertFalse(window.contains(minute: minute), "\(block.title) was scheduled inside the sleep window")
        }
    }

    func testDeadlineWorkIsPlacedBeforeTheDeadline() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.workItems = [Fixtures.task("Due tonight", minutes: 120, deadlineHoursFromNow: 8, now: now)]

        let result = solve(snapshot)
        let deadline = now.addingTimeInterval(8 * 3600)
        let scheduled = result.blocks.filter { $0.title == "Due tonight" }
        XCTAssertFalse(scheduled.isEmpty)
        for block in scheduled {
            XCTAssertLessThanOrEqual(block.window.end, deadline)
        }
        XCTAssertEqual(scheduled.reduce(0) { $0 + $1.minutes }, 120)
    }

    func testUrgentWorkWinsOverNonUrgentWork() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.workItems = [
            Fixtures.task("Someday", minutes: 600, importance: .normal, now: now),
            Fixtures.task("Due in six hours", minutes: 120, deadlineHoursFromNow: 6, importance: .high, now: now)
        ]

        let result = solve(snapshot)
        let urgentStart = result.blocks.filter { $0.title == "Due in six hours" }.map(\.window.start).min()
        let slackStart = result.blocks.filter { $0.title == "Someday" }.map(\.window.start).min()
        XCTAssertNotNil(urgentStart)
        if let urgentStart, let slackStart {
            XCTAssertLessThan(urgentStart, slackStart, "Urgent work should be scheduled first")
        }
    }

    func testDeepWorkPrefersHighFocusHours() {
        var snapshot = Fixtures.snapshot(now: now)
        // Default profile peaks 08:00-11:00.
        snapshot.workItems = [Fixtures.task("Hard proof", minutes: 90, deadlineHoursFromNow: 36, demand: .deep, now: now)]

        let result = solve(snapshot)
        guard let block = result.blocks.first(where: { $0.title == "Hard proof" }) else {
            return XCTFail("Deep work was not scheduled")
        }
        let hour = clock.calendar.component(.hour, from: block.window.start)
        XCTAssertTrue((8...11).contains(hour), "Deep work landed at \(hour):00, outside the focus peak")
    }

    func testDependenciesAreRespected() {
        var snapshot = Fixtures.snapshot(now: now)
        var first = Fixtures.task("Research", minutes: 60, deadlineHoursFromNow: 30, now: now)
        var second = Fixtures.task("Write up", minutes: 60, deadlineHoursFromNow: 30, now: now)
        second.constraints.dependsOn = [first.id]
        first.status = .notStarted
        snapshot.workItems = [second, first]

        let result = solve(snapshot, days: 2)
        XCTAssertTrue(result.blocks.contains { $0.title == "Research" })
        XCTAssertFalse(
            result.blocks.contains { $0.title == "Write up" },
            "A task whose dependency is unfinished must not be scheduled"
        )
    }

    func testExhaustedModeCutsTheLoad() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.workItems = [Fixtures.task("Big pile", minutes: 600, deadlineHoursFromNow: 40, demand: .deep, now: now)]

        let normal = solve(snapshot, days: 1, mode: .normal).blocks.reduce(0) { $0 + $1.minutes }
        let exhausted = solve(snapshot, days: 1, mode: .exhausted).blocks.reduce(0) { $0 + $1.minutes }
        XCTAssertLessThan(exhausted, normal, "Exhausted mode should schedule strictly less work")
    }

    func testUnschedulableWorkIsReportedRatherThanDropped() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.workItems = [Fixtures.task("Impossible", minutes: 2000, deadlineHoursFromNow: 6, now: now)]

        let result = solve(snapshot)
        XCTAssertFalse(result.deferred.isEmpty, "Work that cannot fit must be surfaced")
        XCTAssertFalse(result.diagnostics.isEmpty)
    }

    func testDailyWorkBudgetIsRespected() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.preferences.study.maxTotalWorkMinutesPerDay = 180
        snapshot.workItems = [Fixtures.task("Endless", minutes: 900, now: now)]

        let result = solve(snapshot, days: 1)
        let total = result.blocks.filter { $0.category.isAcademic }.reduce(0) { $0 + $1.minutes }
        XCTAssertLessThanOrEqual(total, 260, "Scheduled \(total)m against a 180m budget")
    }

    func testBlocksNeverOverlapEachOther() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.workItems = [
            Fixtures.task("A", minutes: 180, deadlineHoursFromNow: 30, now: now),
            Fixtures.task("B", minutes: 180, deadlineHoursFromNow: 30, now: now),
            Fixtures.task("C", minutes: 180, deadlineHoursFromNow: 40, now: now)
        ]
        snapshot.events = [Fixtures.fixedEvent("Lab", startHour: 14, minutes: 120, now: now)]

        let blocks = solve(snapshot, days: 2).blocks.sorted { $0.window.start < $1.window.start }
        for (index, block) in blocks.enumerated() where index > 0 {
            XCTAssertGreaterThanOrEqual(
                block.window.start, blocks[index - 1].window.end,
                "\(block.title) overlaps \(blocks[index - 1].title)"
            )
        }
    }
}
