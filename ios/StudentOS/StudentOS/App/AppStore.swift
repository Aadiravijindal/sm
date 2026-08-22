import Foundation
import SwiftUI
import Combine
import os

/// The single source of truth for the running app.
///
/// Every mutation goes through here, and every mutation that changes reality
/// triggers a replan. The views never schedule anything themselves — they
/// describe what happened, and the plan follows.
@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var snapshot: AppSnapshot
    @Published private(set) var isLoaded = false
    @Published private(set) var isReplanning = false
    @Published var lastError: String?
    @Published private(set) var lastReplanChanges: [DayPlan.PlanChange] = []
    /// Bumped every minute so time-sensitive views stay honest.
    @Published private(set) var tick: Date = Date()

    let clock: AppClock
    private let store: SnapshotStore
    let media: MediaVault
    private let logger = Logger(subsystem: "com.studentos.app", category: "AppStore")
    private var saveTask: Task<Void, Never>?
    private var timerCancellable: AnyCancellable?
    private var undoStack: [AppSnapshot] = []

    init(
        clock: AppClock = .system(),
        store: SnapshotStore = SnapshotStore(),
        media: MediaVault = MediaVault(),
        snapshot: AppSnapshot = AppSnapshot()
    ) {
        self.clock = clock
        self.store = store
        self.media = media
        self.snapshot = snapshot
        startTicking()
    }

    var now: Date { clock.now() }

    // MARK: - Lifecycle

    func load() async {
        do {
            var loaded = try await store.load()
            if loaded.preferences.profile.timeZoneIdentifier.isEmpty {
                loaded.preferences.profile.timeZoneIdentifier = TimeZone.current.identifier
            }
            snapshot = loaded
            isLoaded = true
            materialiseSeries()
            applyRetentionPolicy()
            replan(reason: "launch")
        } catch {
            logger.error("Load failed: \(error.localizedDescription, privacy: .public)")
            lastError = error.localizedDescription
            isLoaded = true
        }
    }

    private func startTicking() {
        timerCancellable = Timer.publish(every: 60, on: .main, in: .common)
            .autoconnect()
            .sink { date in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.tick = date
                    self.rollOverIfNeeded(now: date)
                }
            }
    }

    /// Marks elapsed blocks that were never touched, and replans on day change.
    private func rollOverIfNeeded(now: Date) {
        guard isLoaded else { return }
        var changed = false
        if let index = snapshot.plans.firstIndex(where: { clock.isSameDay($0.date, now) }) {
            for blockIndex in snapshot.plans[index].blocks.indices {
                let block = snapshot.plans[index].blocks[blockIndex]
                guard block.outcome == .planned, block.window.end < now.addingTimeInterval(-900) else { continue }
                snapshot.plans[index].blocks[blockIndex].outcome = .missed
                changed = true
            }
        }
        if let last = snapshot.lastPlannedAt, !clock.isSameDay(last, now) {
            learnFromYesterday(now: now)
            replan(reason: "new day")
            changed = true
        }
        if changed { scheduleSave() }
    }

    // MARK: - Persistence

    func scheduleSave() {
        saveTask?.cancel()
        let current = snapshot
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled, let self else { return }
            do {
                try await self.store.save(current)
            } catch {
                await MainActor.run { self.lastError = error.localizedDescription }
            }
        }
    }

    func saveNow() async {
        saveTask?.cancel()
        do { try await store.save(snapshot) } catch { lastError = error.localizedDescription }
    }

    /// Mutates state, records an undo point and persists.
    func mutate(_ body: (inout AppSnapshot) -> Void) {
        undoStack.append(snapshot)
        if undoStack.count > 20 { undoStack.removeFirst() }
        body(&snapshot)
        scheduleSave()
    }

    var canUndo: Bool { !undoStack.isEmpty }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        snapshot = previous
        scheduleSave()
    }

    // MARK: - Planning

    func replan(reason: String, forcedMode: DayMode? = nil) {
        guard isLoaded else { return }
        isReplanning = true
        defer { isReplanning = false }

        let outcome = Replanner(clock: clock).replan(
            snapshot: snapshot, now: now, horizonDays: 7, forcedMode: forcedMode
        )
        for plan in outcome.plans {
            if let index = snapshot.plans.firstIndex(where: { clock.isSameDay($0.date, plan.date) }) {
                snapshot.plans[index] = plan
            } else {
                snapshot.plans.append(plan)
            }
        }
        snapshot.plans.sort { $0.date < $1.date }
        snapshot.lastPlannedAt = now
        lastReplanChanges = outcome.today?.changes ?? []
        logger.debug("Replanned (\(reason, privacy: .public)) mode=\(outcome.mode.rawValue, privacy: .public)")
        pruneHistory()
        scheduleSave()
        Task { await NotificationService.shared.reschedule(from: snapshot, clock: clock) }
    }

    var todayPlan: DayPlan? { snapshot.plan(for: now, clock: clock) }

    var nowState: NowEngine.NowState { NowEngine(clock: clock).state(snapshot: snapshot, now: now) }

    var currentMode: DayMode {
        ModeDetector(clock: clock).detect(snapshot: snapshot, now: now).mode
    }

    func riskAssessments() -> [RiskEngine.Assessment] {
        RiskEngine(clock: clock).assess(snapshot: snapshot, now: now)
    }

    func weekPressure() -> String {
        RiskEngine(clock: clock).weekPressure(snapshot: snapshot, now: now)
    }

    func catchUpPlan() -> CatchUpPlanner.Plan {
        CatchUpPlanner(clock: clock).plan(snapshot: snapshot, now: now)
    }

    func insights() -> [BehaviourLearner.Insight] {
        BehaviourLearner(clock: clock).insights(snapshot: snapshot, now: now)
    }

    func suggestions(forMinutes minutes: Int) -> [NowEngine.Suggestion] {
        NowEngine(clock: clock).suggest(
            snapshot: snapshot,
            now: now,
            window: TimeWindow(start: now, minutes: minutes)
        )
    }

    private func learnFromYesterday(now: Date) {
        let yesterday = clock.adding(days: -1, to: now)
        snapshot = BehaviourLearner(clock: clock).learn(from: snapshot, day: yesterday)
    }

    /// Keeps the snapshot from growing without bound over a degree.
    private func pruneHistory() {
        let cutoff = clock.adding(days: -400, to: now)
        snapshot.plans.removeAll { $0.date < cutoff }
        snapshot.reality.removeAll { $0.window.end < cutoff }
    }

    // MARK: - Events

    func addEvent(_ event: ScheduledEvent) {
        mutate { $0.events.append(event) }
        replan(reason: "event added")
    }

    func updateEvent(_ event: ScheduledEvent) {
        mutate { snapshot in
            guard let index = snapshot.events.firstIndex(where: { $0.id == event.id }) else { return }
            var updated = event
            updated.updatedAt = self.now
            snapshot.events[index] = updated
        }
        replan(reason: "event changed")
    }

    func deleteEvent(_ id: UUID) {
        mutate { $0.events.removeAll { $0.id == id } }
        replan(reason: "event deleted")
    }

    func cancelEvent(_ id: UUID, cancelled: Bool = true) {
        mutate { snapshot in
            guard let index = snapshot.events.firstIndex(where: { $0.id == id }) else { return }
            snapshot.events[index].isCancelled = cancelled
        }
        replan(reason: cancelled ? "class cancelled" : "class reinstated")
    }

    func addSeries(_ series: EventSeries, horizonDays: Int = 120) {
        mutate { snapshot in
            snapshot.series.append(series)
        }
        materialiseSeries(horizonDays: horizonDays)
        replan(reason: "timetable added")
    }

    /// Expands recurring series into concrete events for the planning horizon,
    /// preserving anything the user has already edited or attached to.
    func materialiseSeries(horizonDays: Int = 120) {
        let range = TimeWindow(start: clock.adding(days: -7, to: now), end: clock.adding(days: horizonDays, to: now))
        var generated: [ScheduledEvent] = []
        for series in snapshot.series where series.isActive {
            generated.append(contentsOf: series.materialise(in: range, clock: clock))
        }
        guard !generated.isEmpty else { return }
        mutate { snapshot in
            let existingIDs = Set(snapshot.events.map(\.id))
            for event in generated where !existingIDs.contains(event.id) {
                snapshot.events.append(event)
            }
        }
    }

    // MARK: - Work items

    func addWorkItem(_ item: WorkItem) {
        mutate { $0.workItems.append(item) }
        replan(reason: "task added")
    }

    func updateWorkItem(_ item: WorkItem) {
        mutate { snapshot in
            guard let index = snapshot.workItems.firstIndex(where: { $0.id == item.id }) else { return }
            var updated = item
            updated.updatedAt = self.now
            snapshot.workItems[index] = updated
        }
        replan(reason: "task changed")
    }

    func deleteWorkItem(_ id: UUID) {
        mutate { snapshot in
            snapshot.workItems.removeAll { $0.id == id }
            for index in snapshot.plans.indices {
                snapshot.plans[index].blocks.removeAll { $0.workItemID == id && $0.outcome == .planned }
            }
        }
        replan(reason: "task deleted")
    }

    func completeWorkItem(_ id: UUID) {
        mutate { snapshot in
            guard let index = snapshot.workItems.firstIndex(where: { $0.id == id }) else { return }
            snapshot.workItems[index].complete(at: self.now)
            snapshot.estimation.observe(
                category: snapshot.workItems[index].category,
                estimated: snapshot.workItems[index].estimatedMinutes,
                actual: max(1, snapshot.workItems[index].loggedMinutes)
            )
        }
        replan(reason: "task completed")
    }

    /// Records real work against an item and its block. This is the single most
    /// important write path in the app: it is where reality enters.
    func logWork(workItemID: UUID, minutes: Int, blockID: UUID? = nil, quality: Double? = nil, note: String = "") {
        let end = now
        let start = end.addingTimeInterval(TimeInterval(-minutes) * 60)
        mutate { snapshot in
            if let index = snapshot.workItems.firstIndex(where: { $0.id == workItemID }) {
                snapshot.workItems[index].log(minutes: minutes, at: end)
            }
            snapshot.reality.append(RealityEntry(
                kind: .worked,
                window: TimeWindow(start: start, end: end),
                workItemID: workItemID,
                blockID: blockID,
                note: note,
                quality: quality
            ))
            if let blockID { Self.applyCompletion(blockID: blockID, minutes: minutes, in: &snapshot) }
            let hour = self.clock.calendar.component(.hour, from: start)
            if let quality {
                snapshot.energyProfile.observe(hour: hour, focus: quality, weight: Double(minutes) / 60)
            }
        }
        replan(reason: "work logged")
    }

    func setBlockOutcome(_ blockID: UUID, outcome: BlockOutcome, completedMinutes: Int? = nil) {
        mutate { snapshot in
            for planIndex in snapshot.plans.indices {
                guard let blockIndex = snapshot.plans[planIndex].blocks.firstIndex(where: { $0.id == blockID }) else { continue }
                snapshot.plans[planIndex].blocks[blockIndex].outcome = outcome
                if let completedMinutes {
                    snapshot.plans[planIndex].blocks[blockIndex].completedMinutes = completedMinutes
                }
                let block = snapshot.plans[planIndex].blocks[blockIndex]
                if outcome == .completed, let workID = block.workItemID,
                   let itemIndex = snapshot.workItems.firstIndex(where: { $0.id == workID }) {
                    snapshot.workItems[itemIndex].log(minutes: completedMinutes ?? block.minutes, at: self.now)
                    snapshot.reality.append(RealityEntry(
                        kind: .worked,
                        window: block.window,
                        workItemID: workID,
                        blockID: block.id,
                        source: "block"
                    ))
                }
                if outcome == .skipped || outcome == .missed {
                    snapshot.reality.append(RealityEntry(
                        kind: .missed,
                        window: block.window,
                        workItemID: block.workItemID,
                        eventID: block.eventID,
                        blockID: block.id,
                        source: "block"
                    ))
                }
                break
            }
        }
        replan(reason: "block outcome")
    }

    private static func applyCompletion(blockID: UUID, minutes: Int, in snapshot: inout AppSnapshot) {
        for planIndex in snapshot.plans.indices {
            guard let blockIndex = snapshot.plans[planIndex].blocks.firstIndex(where: { $0.id == blockID }) else { continue }
            snapshot.plans[planIndex].blocks[blockIndex].completedMinutes += minutes
            let block = snapshot.plans[planIndex].blocks[blockIndex]
            snapshot.plans[planIndex].blocks[blockIndex].outcome =
                block.completedMinutes >= block.minutes ? .completed : .partiallyCompleted
            return
        }
    }

    func lockBlock(_ blockID: UUID, locked: Bool = true) {
        mutate { snapshot in
            for planIndex in snapshot.plans.indices {
                guard let blockIndex = snapshot.plans[planIndex].blocks.firstIndex(where: { $0.id == blockID }) else { continue }
                snapshot.plans[planIndex].blocks[blockIndex].isLocked = locked
                return
            }
        }
    }

    // MARK: - University

    func addCourse(_ course: Course) {
        mutate { snapshot in
            snapshot.courses.append(course)
            snapshot.knowledge = KnowledgeGraphBuilder(clock: self.clock).seed(
                course: course, into: snapshot.knowledge, now: self.now
            )
        }
    }

    func updateCourse(_ course: Course) {
        mutate { snapshot in
            guard let index = snapshot.courses.firstIndex(where: { $0.id == course.id }) else { return }
            snapshot.courses[index] = course
            snapshot.knowledge = KnowledgeGraphBuilder(clock: self.clock).seed(
                course: course, into: snapshot.knowledge, now: self.now
            )
        }
    }

    func deleteCourse(_ id: UUID) {
        mutate { snapshot in
            snapshot.courses.removeAll { $0.id == id }
            snapshot.series.removeAll { $0.courseID == id }
            snapshot.events.removeAll { $0.courseID == id && $0.window.start > self.now }
        }
        replan(reason: "course removed")
    }

    /// Adds an assignment and, unless told otherwise, immediately breaks it into
    /// stages so it stops being an intimidating monolith.
    @discardableResult
    func addAssignment(_ assignment: Assignment, decompose: Bool? = nil) -> [WorkItem] {
        let shouldDecompose = decompose ?? snapshot.preferences.study.autoDecomposeAssignments
        var stages: [WorkItem] = []
        mutate { snapshot in
            var assignment = assignment
            if shouldDecompose {
                stages = AssignmentDecomposer(clock: self.clock).decompose(
                    assignment: assignment,
                    estimationModel: snapshot.estimation,
                    now: self.now
                )
                assignment.stageTaskIDs = stages.map(\.id)
                snapshot.workItems.append(contentsOf: stages)
            } else {
                var constraints = ConstraintSet()
                constraints.deadline = assignment.dueDate
                constraints.importance = assignment.importance
                constraints.demand = .deep
                let item = WorkItem(
                    title: assignment.title,
                    details: assignment.details,
                    category: .assignmentWork,
                    constraints: constraints,
                    estimatedMinutes: assignment.estimatedMinutes,
                    courseID: assignment.courseID,
                    assignmentID: assignment.id,
                    createdAt: self.now
                )
                assignment.stageTaskIDs = [item.id]
                stages = [item]
                snapshot.workItems.append(item)
            }
            snapshot.assignments.append(assignment)
        }
        replan(reason: "assignment added")
        return stages
    }

    func submitAssignment(_ id: UUID) {
        mutate { snapshot in
            guard let index = snapshot.assignments.firstIndex(where: { $0.id == id }) else { return }
            snapshot.assignments[index].status = .done
            snapshot.assignments[index].submittedAt = self.now
            for stageID in snapshot.assignments[index].stageTaskIDs {
                if let itemIndex = snapshot.workItems.firstIndex(where: { $0.id == stageID }), snapshot.workItems[itemIndex].isOpen {
                    snapshot.workItems[itemIndex].complete(at: self.now)
                }
            }
        }
        replan(reason: "assignment submitted")
    }

    @discardableResult
    func addExam(_ exam: Exam, buildProgramme: Bool = true) -> [WorkItem] {
        var items: [WorkItem] = []
        mutate { snapshot in
            snapshot.exams.append(exam)
            snapshot.events.append(ScheduledEvent(
                title: exam.title,
                category: .exam,
                window: exam.window,
                constraints: .fixed(importance: .critical, demand: .deep),
                courseID: exam.courseID
            ))
            if buildProgramme {
                items = RevisionScheduler(clock: self.clock).examProgramme(
                    exam: exam,
                    graph: snapshot.knowledge,
                    reviewItems: snapshot.reviewItems,
                    now: self.now
                )
                snapshot.workItems.append(contentsOf: items)
            }
        }
        replan(reason: "exam added")
        return items
    }

    // MARK: - Learning

    func gradeReview(_ itemID: UUID, grade: Int) {
        mutate { snapshot in
            guard let index = snapshot.reviewItems.firstIndex(where: { $0.id == itemID }) else { return }
            let (updated, graph, record) = RevisionScheduler(clock: self.clock).grade(
                item: snapshot.reviewItems[index],
                grade: grade,
                graph: snapshot.knowledge,
                exams: snapshot.exams,
                now: self.now
            )
            snapshot.reviewItems[index] = updated
            snapshot.knowledge = graph
            snapshot.reviewGrades.append(record)
        }
    }

    func recordQuizAnswer(attemptID: UUID, answer: QuizAttempt.Answer) {
        mutate { snapshot in
            guard let index = snapshot.quizAttempts.firstIndex(where: { $0.id == attemptID }) else { return }
            snapshot.quizAttempts[index].answers.append(answer)
            guard let question = snapshot.quizQuestion(answer.questionID) else { return }
            for conceptID in question.conceptIDs {
                snapshot.knowledge = KnowledgeGraphBuilder(clock: self.clock).recordEvidence(
                    conceptID: conceptID,
                    correct: answer.isCorrect,
                    difficulty: question.difficulty,
                    in: snapshot.knowledge,
                    now: self.now
                )
            }
        }
    }

    func weakestConcepts(limit: Int = 8) -> [Concept] {
        snapshot.knowledge.concepts.values
            .filter { $0.evidenceCount > 0 || $0.lastReviewedAt != nil }
            .sorted { $0.decayedMastery(now: now) < $1.decayedMastery(now: now) }
            .prefix(limit)
            .map { $0 }
    }

    // MARK: - Wellbeing

    func logSleep(minutes: Int, endedAt: Date? = nil) {
        let end = endedAt ?? now
        let start = end.addingTimeInterval(TimeInterval(-minutes) * 60)
        mutate { snapshot in
            let date = self.clock.startOfDay(end)
            snapshot.sleepRecords.removeAll { self.clock.isSameDay($0.date, date) }
            snapshot.sleepRecords.append(SleepRecord(date: date, window: TimeWindow(start: start, end: end)))
        }
        replan(reason: "sleep logged")
    }

    func setMode(_ mode: DayMode?, until: Date? = nil) {
        mutate { snapshot in
            snapshot.modeOverride = mode
            snapshot.modeOverrideExpiry = until ?? self.clock.endOfDay(self.now)
        }
        replan(reason: "mode changed", forcedMode: mode)
    }

    // MARK: - Recovery

    @discardableResult
    func recover(situation: RecoveryPlanner.Situation, note: String = "", lostUntil: Date? = nil) -> RecoveryPlanner.Recovery {
        let lostWindow = lostUntil.map { TimeWindow(start: clock.startOfDay(now), end: $0) }
        let recovery = RecoveryPlanner(clock: clock).recover(
            snapshot: snapshot, now: now, situation: situation, note: note, lostWindow: lostWindow
        )
        undoStack.append(snapshot)
        snapshot = recovery.snapshot
        lastReplanChanges = recovery.plans.first?.changes ?? []
        scheduleSave()
        Task { await NotificationService.shared.reschedule(from: snapshot, clock: clock) }
        return recovery
    }

    func applyCatchUp() {
        let plan = catchUpPlan()
        undoStack.append(snapshot)
        snapshot = CatchUpPlanner(clock: clock).apply(plan, to: snapshot, now: now)
        scheduleSave()
    }

    // MARK: - Privacy

    func exportData() async -> Data? {
        try? await store.exportJSON(snapshot)
    }

    func importData(_ data: Data) async -> Bool {
        do {
            let imported = try await store.importJSON(data)
            snapshot = imported
            await saveNow()
            replan(reason: "imported")
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func eraseEverything() async {
        try? await store.eraseEverything()
        snapshot = AppSnapshot()
        undoStack.removeAll()
        await NotificationService.shared.cancelAll()
    }

    func setEncryption(_ enabled: Bool) async {
        mutate { $0.preferences.encryptLocalData = enabled }
        try? await store.setEncryption(enabled: enabled, snapshot: snapshot)
    }

    /// Applies the retention policy to lecture audio, deleting anything expired.
    func applyRetentionPolicy() {
        let policy = snapshot.preferences.audioRetention
        let semesterEnd = snapshot.currentSemester?.endDate
        var deleted: [UUID] = []
        for lecture in snapshot.lectures where lecture.hasAudio {
            guard lecture.processingState == .ready || policy == .deleteAfterProcessing else { continue }
            guard let expiry = policy.expiry(from: lecture.date, semesterEnd: semesterEnd, clock: clock) else { continue }
            guard expiry <= now, let filename = lecture.audioFilename else { continue }
            media.delete(filename)
            deleted.append(lecture.id)
        }
        guard !deleted.isEmpty else { return }
        mutate { snapshot in
            for id in deleted {
                guard let index = snapshot.lectures.firstIndex(where: { $0.id == id }) else { continue }
                snapshot.lectures[index].audioDeletedAt = self.now
                snapshot.lectures[index].audioFilename = nil
            }
        }
    }

    func storageSummary() -> String {
        let bytes = media.totalBytes()
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}
