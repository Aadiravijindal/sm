import Foundation

/// Decides *when* material should be revisited, automatically.
///
/// The user never creates "Study chapter 4 on Friday". A lecture ends, and the
/// review schedule appears — then bends around exam dates and demonstrated
/// mastery.
struct RevisionScheduler {
    let clock: AppClock

    /// Creates review items for everything a lecture introduced, with the first
    /// touch the same evening (the 24-hour window matters more than anything
    /// else in the schedule).
    func scheduleReviews(
        for lecture: Lecture,
        graph: KnowledgeGraph,
        existing: [ReviewItem],
        exams: [Exam],
        now: Date
    ) -> [ReviewItem] {
        guard let notes = lecture.notes else { return [] }
        let conceptIDs = notes.conceptNames.compactMap { graph.concept(named: $0)?.id }.uniqued()
        guard !conceptIDs.isEmpty else { return [] }

        let examDays = nextExamDays(courseID: lecture.courseID, exams: exams, from: now)
        let perConceptMinutes = max(5, min(15, notes.suggestedRevisionMinutes / max(1, conceptIDs.count)))

        // First contact: this evening, or first thing tomorrow if it's already late.
        let tonight = clock.date(onDayOf: lecture.date, minutesSinceMidnight: 20 * 60)
        var firstDue = tonight > now ? tonight : clock.adding(minutes: 60, to: now)
        if clock.minutesSinceMidnight(firstDue) > 22 * 60 {
            firstDue = clock.date(onDayOf: clock.adding(days: 1, to: firstDue), minutesSinceMidnight: 9 * 60)
        }

        return conceptIDs.compactMap { conceptID in
            if existing.contains(where: { $0.conceptID == conceptID && $0.lectureID == lecture.id }) { return nil }
            var item = ReviewItem(
                conceptID: conceptID,
                courseID: lecture.courseID,
                lectureID: lecture.id,
                dueDate: firstDue,
                estimatedMinutes: perConceptMinutes
            )
            if let examDays, examDays < 14 {
                item.intervalDays = min(item.intervalDays, Double(max(1, examDays)) / 3)
            }
            return item
        }
    }

    /// Grades a review, updates both the SR item and the concept's mastery.
    func grade(
        item: ReviewItem,
        grade: Int,
        graph: KnowledgeGraph,
        exams: [Exam],
        now: Date
    ) -> (ReviewItem, KnowledgeGraph, ReviewGrade) {
        var item = item
        let examDays = nextExamDays(courseID: item.courseID, exams: exams, from: now)
        item.record(grade: grade, now: now, examProximityDays: examDays)

        var graph = graph
        if var concept = graph.concepts[item.conceptID] {
            let weight = 1.0 / Double(concept.evidenceCount + 2)
            let target = Double(grade) / 5.0
            concept.mastery = (concept.mastery * (1 - weight) + target * weight).clamped(0, 1)
            concept.evidenceCount += 1
            concept.lastReviewedAt = now
            if grade < 3 {
                concept.weaknessNote = "Blanked on this during review on \(Format.dayLabel(now, calendar: clock.calendar))."
            } else if grade >= 4 {
                concept.weaknessNote = nil
            }
            graph.upsert(concept)
        }

        let record = ReviewGrade(reviewItemID: item.id, conceptID: item.conceptID, grade: grade, date: now)
        return (item, graph, record)
    }

    /// Builds an exam revision programme: every examinable concept, weighted by
    /// how weak it is, spread across the runway to the exam.
    func examProgramme(
        exam: Exam,
        graph: KnowledgeGraph,
        reviewItems: [ReviewItem],
        now: Date
    ) -> [WorkItem] {
        let days = max(1, clock.daysBetween(now, exam.date))
        let concepts: [Concept] = exam.topicConceptIDs.isEmpty
            ? (exam.courseID.map { graph.conceptsForCourse($0) } ?? [])
            : exam.topicConceptIDs.compactMap { graph.concepts[$0] }
        guard !concepts.isEmpty else { return [] }

        let ranked = concepts.sorted { $0.decayedMastery(now: now) < $1.decayedMastery(now: now) }
        let totalMinutes = Int(exam.targetHoursOfRevision * 60)
        let weights = ranked.map { max(0.15, 1 - $0.decayedMastery(now: now)) }
        let weightSum = weights.reduce(0, +)

        var items: [WorkItem] = []
        for (index, concept) in ranked.enumerated() {
            let minutes = max(15, Int(Double(totalMinutes) * (weights[index] / weightSum)))
            // Weak topics first, so if the runway collapses the important work
            // has already happened.
            let dayOffset = Int((Double(index) / Double(ranked.count)) * Double(max(1, days - 1)))
            var constraints = ConstraintSet()
            constraints.importance = .high
            constraints.demand = concept.decayedMastery(now: now) < 0.4 ? .deep : .medium
            constraints.deadline = min(exam.date, clock.endOfDay(clock.adding(days: dayOffset + 1, to: now)))
            constraints.minChunkMinutes = 20
            constraints.maxChunkMinutes = 60
            items.append(WorkItem(
                title: "Revise: \(concept.name)",
                details: concept.summary,
                category: .revision,
                constraints: constraints,
                estimatedMinutes: minutes,
                courseID: exam.courseID,
                conceptIDs: [concept.id],
                createdAt: now,
                updatedAt: now
            ))
        }

        // Past papers, close to the exam, always.
        var paperConstraints = ConstraintSet()
        paperConstraints.importance = .critical
        paperConstraints.demand = .deep
        paperConstraints.deadline = exam.date
        paperConstraints.earliestStart = clock.adding(days: -max(1, days / 3), to: exam.date)
        paperConstraints.minChunkMinutes = 45
        paperConstraints.maxChunkMinutes = 120
        items.append(WorkItem(
            title: "Past papers: \(exam.title)",
            category: .revision,
            constraints: paperConstraints,
            estimatedMinutes: max(60, totalMinutes / 4),
            courseID: exam.courseID,
            createdAt: now,
            updatedAt: now
        ))

        _ = reviewItems
        return items
    }

    private func nextExamDays(courseID: UUID?, exams: [Exam], from now: Date) -> Int? {
        let candidates = exams.filter { $0.date > now && ($0.courseID == courseID || courseID == nil) }
        guard let next = candidates.min(by: { $0.date < $1.date }) else { return nil }
        return max(0, clock.daysBetween(now, next.date))
    }
}
