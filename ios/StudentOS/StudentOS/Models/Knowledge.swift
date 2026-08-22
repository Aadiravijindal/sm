import Foundation

/// A node in the student's personal knowledge graph.
struct Concept: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var summary: String = ""
    var courseID: UUID?
    /// Lectures where this concept was taught or referenced.
    var lectureIDs: [UUID] = []
    var createdAt: Date = Date()

    /// 0...1 estimate of how well the student knows this, decayed over time.
    var mastery: Double = 0
    /// Number of graded interactions (quiz answers, self-rated reviews).
    var evidenceCount: Int = 0
    var lastReviewedAt: Date?
    var lastTestedAt: Date?
    /// Free-text reason the app believes the student is weak here.
    var weaknessNote: String?

    var normalisedName: String { Concept.normalise(name) }

    static func normalise(_ raw: String) -> String {
        raw.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
    }

    /// Mastery decayed toward zero with time since last successful contact.
    func decayedMastery(now: Date, halfLifeDays: Double = 21) -> Double {
        guard let last = lastReviewedAt else { return mastery * 0.6 }
        let days = max(0, now.timeIntervalSince(last) / 86_400)
        let factor = pow(0.5, days / max(1, halfLifeDays))
        return mastery * factor
    }
}

/// A directed edge in the knowledge graph.
struct ConceptEdge: Codable, Hashable, Identifiable {
    enum Relation: String, Codable, CaseIterable, Hashable {
        /// `from` must be understood before `to`.
        case prerequisiteOf
        /// `to` is a narrower case of `from`.
        case specialisationOf
        /// Loosely related; used for revision clustering.
        case relatedTo
        /// `from` is an application/example of `to`.
        case appliesTo

        var label: String {
            switch self {
            case .prerequisiteOf: return "is a prerequisite of"
            case .specialisationOf: return "is a specialisation of"
            case .relatedTo: return "is related to"
            case .appliesTo: return "applies to"
            }
        }
    }

    var id: UUID = UUID()
    var from: UUID
    var to: UUID
    var relation: Relation = .relatedTo
    var strength: Double = 0.5
    var source: String = "derived"
}

struct KnowledgeGraph: Codable, Hashable {
    var concepts: [UUID: Concept] = [:]
    var edges: [ConceptEdge] = []

    func concept(named name: String) -> Concept? {
        let n = Concept.normalise(name)
        return concepts.values.first { $0.normalisedName == n }
    }

    mutating func upsert(_ concept: Concept) {
        concepts[concept.id] = concept
    }

    mutating func addEdge(from: UUID, to: UUID, relation: ConceptEdge.Relation, strength: Double = 0.5, source: String = "derived") {
        guard from != to else { return }
        if let idx = edges.firstIndex(where: { $0.from == from && $0.to == to && $0.relation == relation }) {
            edges[idx].strength = min(1, edges[idx].strength + strength * 0.5)
            return
        }
        edges.append(ConceptEdge(from: from, to: to, relation: relation, strength: strength, source: source))
    }

    func prerequisites(of id: UUID) -> [Concept] {
        edges.filter { $0.to == id && $0.relation == .prerequisiteOf }
            .compactMap { concepts[$0.from] }
    }

    func dependents(of id: UUID) -> [Concept] {
        edges.filter { $0.from == id && $0.relation == .prerequisiteOf }
            .compactMap { concepts[$0.to] }
    }

    func neighbours(of id: UUID) -> [Concept] {
        let ids = Set(edges.filter { $0.from == id || $0.to == id }.flatMap { [$0.from, $0.to] }).subtracting([id])
        return ids.compactMap { concepts[$0] }
    }

    /// Walks backwards through prerequisites to find the weakest foundation
    /// under a struggling concept. This is what answers "why am I struggling
    /// with integration?" with "you never nailed the chain rule".
    func weakestFoundation(of id: UUID, now: Date, maxDepth: Int = 4) -> [Concept] {
        var visited: Set<UUID> = [id]
        var frontier: [(UUID, Int)] = [(id, 0)]
        var weak: [Concept] = []
        while let (current, depth) = frontier.first {
            frontier.removeFirst()
            guard depth < maxDepth else { continue }
            for prereq in prerequisites(of: current) where !visited.contains(prereq.id) {
                visited.insert(prereq.id)
                frontier.append((prereq.id, depth + 1))
                if prereq.decayedMastery(now: now) < 0.5 { weak.append(prereq) }
            }
        }
        return weak.sorted { $0.decayedMastery(now: now) < $1.decayedMastery(now: now) }
    }

    func conceptsForCourse(_ courseID: UUID) -> [Concept] {
        concepts.values.filter { $0.courseID == courseID }.sorted { $0.name < $1.name }
    }
}
