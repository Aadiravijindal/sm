import XCTest
@testable import StudentOS

final class RiskEngineTests: XCTestCase {
    private let now = Fixtures.monday
    private var clock: AppClock { Fixtures.clock(now) }

    func testUnscheduledWorkAgainstATightDeadlineIsHighRisk() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.workItems = [Fixtures.task("Report", minutes: 300, deadlineHoursFromNow: 7, now: now)]
        let assessments = RiskEngine(clock: clock).assess(snapshot: snapshot, now: now)
        XCTAssertEqual(assessments.count, 1)
        XCTAssertGreaterThanOrEqual(assessments[0].level, .high)
        XCTAssertNotNil(assessments[0].recommendation)
    }

    func testFullyScheduledWorkWithSlackIsLowRisk() {
        var snapshot = Fixtures.snapshot(now: now)
        let task = Fixtures.task("Reading", minutes: 60, deadlineHoursFromNow: 72, now: now)
        snapshot.workItems = [task]
        let outcome = Replanner(clock: clock).replan(snapshot: snapshot, now: now, horizonDays: 4)
        snapshot.plans = outcome.plans

        let assessment = RiskEngine(clock: clock).assess(item: task, snapshot: snapshot, now: now)
        XCTAssertNotNil(assessment)
        XCTAssertLessThanOrEqual(assessment!.level, .low)
    }

    func testEstimationBiasInflatesRemainingWork() {
        var snapshot = Fixtures.snapshot(now: now)
        for _ in 0..<10 {
            snapshot.estimation.observe(category: .study, estimated: 60, actual: 90)
        }
        snapshot.workItems = [Fixtures.task("Coursework", minutes: 60, deadlineHoursFromNow: 24, now: now)]
        let assessment = RiskEngine(clock: clock).assess(snapshot: snapshot, now: now).first
        XCTAssertNotNil(assessment)
        XCTAssertGreaterThan(assessment!.remainingMinutes, 60, "History should inflate the estimate")
    }
}

final class RecoveryTests: XCTestCase {
    private let now = Fixtures.monday
    private var clock: AppClock { Fixtures.clock(now) }

    func testSleepingLateMarksMissedBlocksAndRebuilds() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.workItems = [Fixtures.task("Essay", minutes: 180, deadlineHoursFromNow: 48, now: now)]
        snapshot.plans = Replanner(clock: clock).replan(snapshot: snapshot, now: now, horizonDays: 3).plans

        let lateMorning = clock.date(onDayOf: now, minutesSinceMidnight: 13 * 60)
        let recovery = RecoveryPlanner(clock: clock).recover(
            snapshot: snapshot,
            now: lateMorning,
            situation: .sleptLate,
            note: "slept until 1",
            lostWindow: TimeWindow(start: clock.startOfDay(now), end: lateMorning)
        )

        XCTAssertEqual(recovery.mode, .recovery)
        XCTAssertFalse(recovery.message.isEmpty)
        XCTAssertFalse(recovery.bullets.isEmpty)

        let today = recovery.plans.first
        XCTAssertNotNil(today)
        for block in today!.blocks where block.outcome == .planned {
            XCTAssertGreaterThanOrEqual(block.window.end, lateMorning, "Nothing should still be planned in lost time")
        }
        XCTAssertTrue(recovery.snapshot.reality.contains { $0.kind == .slept })
    }

    func testExhaustionProtectsSleepRatherThanCramming() {
        var snapshot = Fixtures.snapshot(now: now)
        snapshot.sleepRecords = [
            SleepRecord(date: clock.startOfDay(now), window: TimeWindow(start: now.addingTimeInterval(-4 * 3600), minutes: 4 * 60))
        ]
        snapshot.workItems = [Fixtures.task("Everything", minutes: 600, deadlineHoursFromNow: 60, demand: .deep, now: now)]

        let recovery = RecoveryPlanner(clock: clock).recover(snapshot: snapshot, now: now, situation: .exhausted)
        XCTAssertEqual(recovery.mode, .exhausted)
        let scheduled = recovery.plans.first?.blocks.reduce(0) { $0 + $1.minutes } ?? 0
        XCTAssertLessThan(scheduled, 400, "Exhausted recovery should not cram")
        XCTAssertGreaterThanOrEqual(recovery.snapshot.preferences.sleep.targetMinutes, 8 * 60)
    }

    func testCancelledClassBecomesUsableTime() {
        var snapshot = Fixtures.snapshot(now: now)
        var lecture = Fixtures.fixedEvent("Physics", startHour: 10, minutes: 120, now: now)
        snapshot.events = [lecture]
        snapshot.workItems = [Fixtures.task("Assignment", minutes: 600, deadlineHoursFromNow: 30, now: now)]

        let before = Replanner(clock: clock).replan(snapshot: snapshot, now: now, horizonDays: 1)
        let blockedDuringClass = before.today?.blocks.filter { $0.window.overlaps(lecture.window) } ?? []
        XCTAssertTrue(blockedDuringClass.isEmpty, "Nothing may be planned over a live class")

        lecture.isCancelled = true
        snapshot.events = [lecture]
        snapshot.plans = []
        let after = Replanner(clock: clock).replan(snapshot: snapshot, now: now, horizonDays: 1)
        let reclaimed = after.today?.blocks.filter { $0.window.overlaps(lecture.window) } ?? []
        XCTAssertFalse(reclaimed.isEmpty, "A cancelled class should free its time for work")
    }

}

final class CatchUpTests: XCTestCase {
    private let now = Fixtures.monday
    private var clock: AppClock { Fixtures.clock(now) }

    func testBacklogIsSpreadAndNeverAllOnOneDay() {
        var snapshot = Fixtures.snapshot(now: now)
        // Three days of missed academic blocks.
        for offset in 1...3 {
            let day = clock.adding(days: -offset, to: now)
            var plan = DayPlan(date: clock.startOfDay(day))
            plan.blocks = [
                ScheduleBlock(
                    window: TimeWindow(start: clock.date(onDayOf: day, minutesSinceMidnight: 10 * 60), minutes: 90),
                    subject: .work(UUID()),
                    title: "Missed session",
                    category: .study,
                    demand: .deep,
                    flexibility: .flexible,
                    importance: .high,
                    outcome: .missed
                )
            ]
            snapshot.plans.append(plan)
        }

        let plan = CatchUpPlanner(clock: clock).plan(snapshot: snapshot, now: now)
        XCTAssertEqual(plan.backlogMinutes, 270)
        XCTAssertFalse(plan.allocations.isEmpty)
        let biggest = plan.allocations.map(\.minutes).max() ?? 0
        XCTAssertLessThanOrEqual(biggest, Int(Double(plan.backlogMinutes) * 0.45), "No single day should absorb the whole backlog")
        XCTAssertFalse(plan.message.isEmpty)
    }

    func testNoBacklogProducesAnHonestAnswer() {
        let snapshot = Fixtures.snapshot(now: now)
        let plan = CatchUpPlanner(clock: clock).plan(snapshot: snapshot, now: now)
        XCTAssertEqual(plan.backlogMinutes, 0)
        XCTAssertTrue(plan.isFullyRecoverable)
    }
}

final class DecomposerTests: XCTestCase {
    private let now = Fixtures.monday
    private var clock: AppClock { Fixtures.clock(now) }

    func testProjectDecomposesIntoOrderedDependentStages() {
        let assignment = Assignment(
            title: "Compilers project",
            details: "Implement a parser",
            dueDate: now.addingTimeInterval(14 * 86_400),
            estimatedMinutes: 600
        )
        let stages = AssignmentDecomposer(clock: clock).decompose(
            assignment: assignment, estimationModel: EstimationModel(), now: now
        )

        XCTAssertGreaterThan(stages.count, 4)
        XCTAssertEqual(stages.first?.stageIndex, 0)
        // Every stage but the first depends on its predecessor.
        for (index, stage) in stages.enumerated() where index > 0 {
            XCTAssertEqual(stage.constraints.dependsOn, [stages[index - 1].id])
        }
        // Internal deadlines are monotonic and land before the real one.
        var previous = now
        for stage in stages {
            let deadline = stage.constraints.deadline!
            XCTAssertGreaterThanOrEqual(deadline, previous)
            XCTAssertLessThanOrEqual(deadline, assignment.dueDate)
            previous = deadline
        }
        let total = stages.reduce(0) { $0 + $1.estimatedMinutes }
        XCTAssertEqual(Double(total), 600, accuracy: 60)
    }

    func testEssayAndProjectUseDifferentTemplates() {
        let essay = AssignmentDecomposer.template(for: "History essay", details: "", totalMinutes: 300)
        let project = AssignmentDecomposer.template(for: "Robotics project", details: "", totalMinutes: 300)
        XCTAssertNotEqual(essay.stages.map(\.title), project.stages.map(\.title))
    }

    func testReflowPushesLaterStagesWhenOneOverruns() {
        var assignment = Assignment(title: "Essay", dueDate: now.addingTimeInterval(5 * 86_400), estimatedMinutes: 300)
        var stages = AssignmentDecomposer(clock: clock).decompose(
            assignment: assignment, estimationModel: EstimationModel(), now: now
        )
        stages[0].estimatedMinutes += 200
        let reflowed = AssignmentDecomposer(clock: clock).reflow(stages: stages, assignment: assignment, now: now)
        for stage in reflowed {
            XCTAssertLessThanOrEqual(stage.constraints.deadline!, assignment.dueDate)
        }
        assignment.status = .inProgress
    }
}

final class LearningTests: XCTestCase {
    private let now = Fixtures.monday
    private var clock: AppClock { Fixtures.clock(now) }

    func testSM2IntervalsGrowOnSuccessAndResetOnFailure() {
        var item = ReviewItem(conceptID: UUID(), dueDate: now)
        item.record(grade: 5, now: now, examProximityDays: nil)
        XCTAssertEqual(item.intervalDays, 1)
        item.record(grade: 5, now: now, examProximityDays: nil)
        XCTAssertEqual(item.intervalDays, 4)
        item.record(grade: 5, now: now, examProximityDays: nil)
        XCTAssertGreaterThan(item.intervalDays, 4)

        let beforeLapses = item.lapses
        item.record(grade: 1, now: now, examProximityDays: nil)
        XCTAssertEqual(item.intervalDays, 1)
        XCTAssertEqual(item.lapses, beforeLapses + 1)
    }

    func testExamProximityCompressesIntervals() {
        var item = ReviewItem(conceptID: UUID(), dueDate: now)
        item.repetitions = 5
        item.intervalDays = 30
        item.record(grade: 5, now: now, examProximityDays: 6)
        XCTAssertLessThanOrEqual(item.intervalDays, 2.1, "Intervals must compress before an exam")
    }

    func testKnowledgeGraphFindsWeakPrerequisite() {
        var graph = KnowledgeGraph()
        var chain = Concept(name: "Chain rule")
        chain.mastery = 0.2
        chain.lastReviewedAt = now
        var integration = Concept(name: "Integration by parts")
        integration.mastery = 0.5
        integration.lastReviewedAt = now
        graph.upsert(chain)
        graph.upsert(integration)
        graph.addEdge(from: chain.id, to: integration.id, relation: .prerequisiteOf, strength: 0.9)

        let weak = graph.weakestFoundation(of: integration.id, now: now)
        XCTAssertEqual(weak.first?.name, "Chain rule")

        let diagnosis = KnowledgeGraphBuilder(clock: clock).diagnose(
            conceptID: integration.id, graph: graph, now: now
        )
        XCTAssertNotNil(diagnosis)
        XCTAssertTrue(diagnosis!.explanation.contains("Chain rule"))
    }

    func testMasteryDecaysWithoutReview() {
        var concept = Concept(name: "Normalisation")
        concept.mastery = 1.0
        concept.lastReviewedAt = now
        let later = now.addingTimeInterval(42 * 86_400)
        XCTAssertLessThan(concept.decayedMastery(now: later), 0.3)
    }

    func testEstimationModelConvergesOnTheObservedRatio() {
        var model = EstimationModel()
        for _ in 0..<20 {
            model.observe(category: .assignmentWork, estimated: 60, actual: 90)
        }
        XCTAssertEqual(model.multiplier(for: .assignmentWork), 1.5, accuracy: 0.15)
        XCTAssertEqual(Double(model.corrected(minutes: 60, category: .assignmentWork)), 90, accuracy: 10)
        XCTAssertNotNil(model.insight(for: .assignmentWork))
    }

    func testEnergyProfileLearnsFromObservations() {
        var profile = EnergyProfile.default
        let before = profile.hourlyFocus[22]
        for _ in 0..<20 { profile.observe(hour: 22, focus: 0.95, weight: 1) }
        XCTAssertGreaterThan(profile.hourlyFocus[22], before)
    }

    func testLocalQuizGeneratorProducesQuestionsFromDefinitions() {
        let material = QuizService.Material(
            topic: "Databases",
            text: "…",
            conceptIDs: [],
            definitions: [
                "Normalisation": "Structuring relational data to reduce redundancy",
                "Functional dependency": "A constraint between two sets of attributes",
                "BCNF": "A normal form stricter than 3NF",
                "Primary key": "A minimal set of attributes uniquely identifying a row"
            ],
            keyPoints: ["Normalisation reduces update anomalies"],
            emphasis: ["You should definitely understand 3NF before the midterm"]
        )
        let questions = LocalQuizGenerator().generate(
            from: material, difficulty: 2, count: 6, courseID: nil, lectureID: nil
        )
        XCTAssertFalse(questions.isEmpty)
        XCTAssertTrue(questions.contains { $0.kind == .multipleChoice })
        for question in questions where question.kind == .multipleChoice {
            XCTAssertGreaterThanOrEqual(question.choices.count, 3)
            XCTAssertNotNil(question.correctIndex)
        }
    }

    func testShortAnswerGradingIsForgivingAboutWordingNotContent() {
        let good = LocalQuizGenerator.gradeShortAnswer(
            expected: "Normalisation structures relational data to reduce redundancy",
            given: "It structures relational data so there is less redundancy"
        )
        XCTAssertTrue(good.isCorrect)

        let bad = LocalQuizGenerator.gradeShortAnswer(
            expected: "Normalisation structures relational data to reduce redundancy",
            given: "Something about tables I think"
        )
        XCTAssertFalse(bad.isCorrect)
    }
}
