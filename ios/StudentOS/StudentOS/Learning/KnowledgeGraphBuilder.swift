import Foundation

/// Builds and maintains the student's personal knowledge graph from lectures,
/// syllabi and their own performance.
struct KnowledgeGraphBuilder {
    let clock: AppClock

    /// Folds a processed lecture into the graph: creates missing concepts, links
    /// them to the lecture, and infers prerequisite edges from earlier lectures
    /// in the same course.
    func integrate(
        lecture: Lecture,
        into graph: KnowledgeGraph,
        allLectures: [Lecture],
        now: Date
    ) -> KnowledgeGraph {
        var graph = graph
        guard let notes = lecture.notes else { return graph }

        var idsThisLecture: [UUID] = []
        for name in notes.conceptNames.uniqued() {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 2 else { continue }
            var concept = graph.concept(named: trimmed) ?? Concept(
                name: trimmed,
                courseID: lecture.courseID,
                createdAt: now
            )
            if !concept.lectureIDs.contains(lecture.id) { concept.lectureIDs.append(lecture.id) }
            if concept.summary.isEmpty, let definition = notes.definitions[trimmed] {
                concept.summary = definition
            }
            if concept.courseID == nil { concept.courseID = lecture.courseID }
            graph.upsert(concept)
            idsThisLecture.append(concept.id)
        }

        // Concepts taught together in one lecture are at least related.
        for (i, a) in idsThisLecture.enumerated() {
            for b in idsThisLecture.dropFirst(i + 1) {
                graph.addEdge(from: a, to: b, relation: .relatedTo, strength: 0.3, source: "co-occurrence")
            }
        }

        // A concept that appeared in an earlier lecture of the same course and
        // is referenced again here is very likely a prerequisite of the new
        // material introduced today.
        let earlier = allLectures
            .filter { $0.courseID == lecture.courseID && $0.date < lecture.date }
            .sorted { $0.date > $1.date }
            .prefix(6)

        let earlierNames = Set(earlier.flatMap { $0.notes?.conceptNames ?? [] }.map(Concept.normalise))
        let newNames = idsThisLecture.compactMap { graph.concepts[$0] }.filter { !earlierNames.contains($0.normalisedName) }
        let revisitedIDs = idsThisLecture.compactMap { graph.concepts[$0] }
            .filter { earlierNames.contains($0.normalisedName) }
            .map(\.id)

        for old in revisitedIDs {
            for new in newNames {
                graph.addEdge(from: old, to: new.id, relation: .prerequisiteOf, strength: 0.45, source: "sequence")
            }
        }

        // Explicit prerequisite language in the transcript is stronger evidence.
        if let transcript = lecture.transcript {
            for edge in Self.explicitPrerequisites(in: transcript.fullText, graph: graph) {
                graph.addEdge(from: edge.0, to: edge.1, relation: .prerequisiteOf, strength: 0.8, source: "stated")
            }
        }

        return graph
    }

    /// Seeds the graph from a syllabus, which usually lists topics in
    /// dependency order.
    func seed(course: Course, into graph: KnowledgeGraph, now: Date) -> KnowledgeGraph {
        var graph = graph
        var previous: UUID?
        for topic in course.syllabusTopics {
            let trimmed = topic.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            var concept = graph.concept(named: trimmed) ?? Concept(name: trimmed, courseID: course.id, createdAt: now)
            if concept.courseID == nil { concept.courseID = course.id }
            graph.upsert(concept)
            if let previous {
                graph.addEdge(from: previous, to: concept.id, relation: .prerequisiteOf, strength: 0.35, source: "syllabus")
            }
            previous = concept.id
        }
        return graph
    }

    /// Records the outcome of a graded interaction against a concept.
    func recordEvidence(
        conceptID: UUID,
        correct: Bool,
        difficulty: Int,
        in graph: KnowledgeGraph,
        now: Date
    ) -> KnowledgeGraph {
        var graph = graph
        guard var concept = graph.concepts[conceptID] else { return graph }
        let weight = 1.0 / Double(concept.evidenceCount + 3)
        let target = correct ? min(1.0, 0.6 + Double(difficulty) * 0.1) : max(0.0, 0.35 - Double(difficulty) * 0.05)
        concept.mastery = (concept.mastery * (1 - weight) + target * weight).clamped(0, 1)
        concept.evidenceCount += 1
        concept.lastTestedAt = now
        if correct { concept.lastReviewedAt = now }
        concept.weaknessNote = correct ? nil : "Missed a level-\(difficulty) question on \(Format.dayLabel(now, calendar: clock.calendar))."
        graph.upsert(concept)
        return graph
    }

    /// Explains a struggle: "you're missing the prerequisite".
    func diagnose(conceptID: UUID, graph: KnowledgeGraph, now: Date) -> (concept: Concept, weakFoundations: [Concept], explanation: String)? {
        guard let concept = graph.concepts[conceptID] else { return nil }
        let weak = graph.weakestFoundation(of: conceptID, now: now)
        let explanation: String
        if weak.isEmpty {
            explanation = "The foundations under \(concept.name) look solid — this is about practice with \(concept.name) itself."
        } else {
            let names = weak.prefix(2).map(\.name).joined(separator: " and ")
            explanation = "You're missing the prerequisite: \(names). \(concept.name) builds directly on \(weak.count == 1 ? "it" : "them"), so it will keep feeling impossible until \(weak.count == 1 ? "that is" : "those are") solid."
        }
        return (concept, weak, explanation)
    }

    /// Very cheap on-device detector for stated prerequisites, used when the
    /// user has cloud processing switched off.
    static func explicitPrerequisites(in text: String, graph: KnowledgeGraph) -> [(UUID, UUID)] {
        let markers = ["builds on", "relies on", "depends on", "requires you to know", "assumes you know", "as we saw with", "recall from"]
        let sentences = text.components(separatedBy: CharacterSet(charactersIn: ".!?\n"))
        var out: [(UUID, UUID)] = []
        for sentence in sentences {
            let lower = sentence.lowercased()
            guard let marker = markers.first(where: { lower.contains($0) }) else { continue }
            guard let range = lower.range(of: marker) else { continue }
            let before = String(lower[lower.startIndex..<range.lowerBound])
            let after = String(lower[range.upperBound...])
            let target = graph.concepts.values.first { before.contains($0.normalisedName) }
            let source = graph.concepts.values.first { after.contains($0.normalisedName) }
            if let target, let source, target.id != source.id {
                out.append((source.id, target.id))
            }
        }
        return out
    }
}
