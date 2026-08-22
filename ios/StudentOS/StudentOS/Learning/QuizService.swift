import Foundation
import Combine

/// Generates questions from the student's *own* material, and marks answers.
///
/// The on-device generator is genuinely usable: cloze deletions from real
/// definitions, true/false from key points, and recall prompts from concepts —
/// so exam prep works on a train with no signal.
@MainActor
final class QuizService: ObservableObject {
    @Published private(set) var isGenerating = false
    @Published var lastError: String?

    private let store: AppStore
    private let providerFactory: @MainActor () -> AIProvider?

    init(store: AppStore, providerFactory: @escaping @MainActor () -> AIProvider?) {
        self.store = store
        self.providerFactory = providerFactory
    }

    // MARK: - Generation

    func generate(
        courseID: UUID?,
        conceptIDs: [UUID] = [],
        lectureID: UUID? = nil,
        difficulty: Int = 2,
        count: Int = 8
    ) async -> [QuizQuestion] {
        isGenerating = true
        defer { isGenerating = false }

        let material = sourceMaterial(courseID: courseID, conceptIDs: conceptIDs, lectureID: lectureID)
        guard !material.text.isEmpty else {
            lastError = "There's nothing recorded for this yet. Record a lecture or add notes first."
            return []
        }

        if store.snapshot.preferences.ai.processingLocation != .onDeviceOnly,
           store.snapshot.preferences.ai.shareTranscriptsWithCloud,
           let provider = providerFactory(), provider.isAvailable {
            if let questions = await generateWithModel(
                provider: provider, material: material, difficulty: difficulty, count: count,
                courseID: courseID, lectureID: lectureID
            ), !questions.isEmpty {
                store.mutate { $0.quizQuestions.append(contentsOf: questions) }
                return questions
            }
        }

        let questions = LocalQuizGenerator().generate(
            from: material, difficulty: difficulty, count: count, courseID: courseID, lectureID: lectureID
        )
        store.mutate { $0.quizQuestions.append(contentsOf: questions) }
        if questions.isEmpty { lastError = "Not enough material yet to write questions from." }
        return questions
    }

    /// Weak-topic drill: pulls the concepts the user is actually worst at.
    func generateForWeakest(count: Int = 8, difficulty: Int = 3) async -> [QuizQuestion] {
        let weak = store.weakestConcepts(limit: 6)
        guard !weak.isEmpty else {
            lastError = "I don't know your weak spots yet — do a review or a quiz first."
            return []
        }
        return await generate(
            courseID: weak.first?.courseID,
            conceptIDs: weak.map(\.id),
            difficulty: difficulty,
            count: count
        )
    }

    private func generateWithModel(
        provider: AIProvider,
        material: Material,
        difficulty: Int,
        count: Int,
        courseID: UUID?,
        lectureID: UUID?
    ) async -> [QuizQuestion]? {
        let request = AIRequest(
            system: Prompts.quizGeneration(
                topic: material.topic,
                difficulty: difficulty,
                count: count,
                sourceMaterial: String(material.text.prefix(24_000))
            ),
            messages: [AIMessage(role: .user, text: "Write the questions.")],
            tools: [],
            maxTokens: 3000,
            temperature: 0.6,
            model: store.snapshot.preferences.ai.model
        )

        do {
            let response = try await provider.complete(request)
            guard let json = LecturePipeline.extractJSON(from: response.text),
                  let items = json["questions"]?.arrayValue else { return nil }
            return items.compactMap { item -> QuizQuestion? in
                guard let prompt = item["prompt"]?.stringValue, !prompt.isEmpty else { return nil }
                let conceptName = item["concept"]?.stringValue
                let conceptID = conceptName.flatMap { store.snapshot.knowledge.concept(named: $0)?.id }
                return QuizQuestion(
                    kind: QuizQuestion.Kind(rawValue: item["kind"]?.stringValue ?? "") ?? .shortAnswer,
                    prompt: prompt,
                    choices: item["choices"]?.arrayValue?.compactMap(\.stringValue) ?? [],
                    correctIndex: item["correctIndex"]?.intValue,
                    correctAnswer: item["correctAnswer"]?.stringValue ?? "",
                    explanation: item["explanation"]?.stringValue ?? "",
                    conceptIDs: conceptID.map { [$0] } ?? [],
                    courseID: courseID,
                    lectureID: lectureID,
                    difficulty: item["difficulty"]?.intValue ?? difficulty,
                    source: "cloud"
                )
            }
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    // MARK: - Marking

    func mark(question: QuizQuestion, answer: String, selectedIndex: Int?) async -> QuizAttempt.Answer {
        switch question.kind {
        case .multipleChoice, .trueFalse:
            let correct = selectedIndex != nil && selectedIndex == question.correctIndex
            return QuizAttempt.Answer(
                questionID: question.id,
                given: selectedIndex.flatMap { question.choices[safe: $0] } ?? answer,
                selectedIndex: selectedIndex,
                isCorrect: correct,
                feedback: correct ? question.explanation : "Not quite. \(question.explanation)"
            )

        case .shortAnswer, .explain:
            let local = LocalQuizGenerator.gradeShortAnswer(expected: question.correctAnswer, given: answer)
            if store.snapshot.preferences.ai.processingLocation != .onDeviceOnly,
               let provider = providerFactory(), provider.isAvailable {
                let request = AIRequest(
                    system: Prompts.gradeFreeText(question: question.prompt, expected: question.correctAnswer, answer: answer),
                    messages: [AIMessage(role: .user, text: "Mark it.")],
                    tools: [],
                    maxTokens: 400,
                    temperature: 0.1
                )
                if let response = try? await provider.complete(request),
                   let json = LecturePipeline.extractJSON(from: response.text) {
                    return QuizAttempt.Answer(
                        questionID: question.id,
                        given: answer,
                        isCorrect: json["correct"]?.boolValue ?? local.isCorrect,
                        feedback: json["feedback"]?.stringValue ?? local.feedback
                    )
                }
            }
            return QuizAttempt.Answer(
                questionID: question.id,
                given: answer,
                isCorrect: local.isCorrect,
                feedback: local.feedback
            )
        }
    }

    // MARK: - Material

    struct Material {
        var topic: String
        var text: String
        var conceptIDs: [UUID]
        var definitions: [String: String]
        var keyPoints: [String]
        var emphasis: [String]
    }

    func sourceMaterial(courseID: UUID?, conceptIDs: [UUID], lectureID: UUID?) -> Material {
        let snapshot = store.snapshot
        var lectures = snapshot.lectures.filter { $0.isReady }
        if let lectureID { lectures = lectures.filter { $0.id == lectureID } }
        else if let courseID { lectures = lectures.filter { $0.courseID == courseID } }

        let concepts = conceptIDs.compactMap { snapshot.knowledge.concepts[$0] }
        if !concepts.isEmpty {
            let names = Set(concepts.map(\.normalisedName))
            let filtered = lectures.filter { lecture in
                (lecture.notes?.conceptNames ?? []).contains { names.contains(Concept.normalise($0)) }
            }
            if !filtered.isEmpty { lectures = filtered }
        }

        var definitions: [String: String] = [:]
        var keyPoints: [String] = []
        var emphasis: [String] = []
        var chunks: [String] = []

        for lecture in lectures.sorted(by: { $0.date > $1.date }).prefix(8) {
            guard let notes = lecture.notes else { continue }
            definitions.merge(notes.definitions) { current, _ in current }
            keyPoints.append(contentsOf: notes.keyPoints.map(\.text))
            emphasis.append(contentsOf: notes.professorEmphasis.map(\.quote))
            chunks.append("""
            ## \(lecture.title) — \(Format.dayLabel(lecture.date, calendar: store.clock.calendar))
            \(notes.summary)
            Key points: \(notes.keyPoints.map(\.text).prefix(12).joined(separator: " • "))
            Definitions: \(notes.definitions.map { "\($0.key): \($0.value)" }.joined(separator: " • "))
            Emphasised: \(notes.professorEmphasis.map(\.quote).joined(separator: " • "))
            """)
        }

        let topic: String
        if let concept = concepts.first { topic = concept.name }
        else if let course = snapshot.course(courseID) { topic = course.title }
        else { topic = "your recent lectures" }

        return Material(
            topic: topic,
            text: chunks.joined(separator: "\n\n"),
            conceptIDs: concepts.map(\.id),
            definitions: definitions,
            keyPoints: keyPoints,
            emphasis: emphasis
        )
    }
}

/// Deterministic question construction from the user's own notes.
struct LocalQuizGenerator {
    func generate(
        from material: QuizService.Material,
        difficulty: Int,
        count: Int,
        courseID: UUID?,
        lectureID: UUID?
    ) -> [QuizQuestion] {
        var questions: [QuizQuestion] = []
        let terms = Array(material.definitions.keys)

        // 1. Definition recall, as multiple choice with real distractors.
        for (term, definition) in material.definitions {
            guard questions.count < count else { break }
            let distractors = material.definitions
                .filter { $0.key != term }
                .values
                .shuffled()
                .prefix(3)
                .map { String($0.prefix(120)) }
            guard distractors.count >= 2 else { continue }
            var choices = ([String(definition.prefix(120))] + distractors).shuffled()
            let correctIndex = choices.firstIndex(of: String(definition.prefix(120))) ?? 0
            if choices.count > 4 { choices = Array(choices.prefix(4)) }
            questions.append(QuizQuestion(
                kind: .multipleChoice,
                prompt: "Which of these best describes \(term)?",
                choices: choices,
                correctIndex: correctIndex,
                correctAnswer: definition,
                explanation: "From your lecture notes: \(definition)",
                courseID: courseID,
                lectureID: lectureID,
                difficulty: max(1, difficulty - 1),
                source: "on-device"
            ))
        }

        // 2. Cloze deletion from key points containing a known term.
        for point in material.keyPoints.shuffled() {
            guard questions.count < count else { break }
            guard let term = terms.first(where: { point.localizedCaseInsensitiveContains($0) }) else { continue }
            let blanked = point.replacingOccurrences(of: term, with: "______", options: [.caseInsensitive])
            guard blanked != point else { continue }
            questions.append(QuizQuestion(
                kind: .shortAnswer,
                prompt: "Fill the gap: \(blanked)",
                correctAnswer: term,
                explanation: "The original line from your notes was: \(point)",
                courseID: courseID,
                lectureID: lectureID,
                difficulty: difficulty,
                source: "on-device"
            ))
        }

        // 3. Emphasis → true/false, because these are the examinable ones.
        for quote in material.emphasis.shuffled() {
            guard questions.count < count else { break }
            questions.append(QuizQuestion(
                kind: .explain,
                prompt: "Your lecturer stressed this: \"\(quote.prefix(200))\". Explain why it matters, in your own words.",
                correctAnswer: quote,
                explanation: "This was flagged in the lecture as something to understand properly.",
                courseID: courseID,
                lectureID: lectureID,
                difficulty: min(5, difficulty + 1),
                source: "on-device"
            ))
        }

        // 4. Plain recall on any remaining concepts.
        for term in terms.shuffled() {
            guard questions.count < count else { break }
            if questions.contains(where: { $0.prompt.contains(term) }) { continue }
            questions.append(QuizQuestion(
                kind: .shortAnswer,
                prompt: "Define \(term).",
                correctAnswer: material.definitions[term] ?? term,
                explanation: material.definitions[term] ?? "",
                courseID: courseID,
                lectureID: lectureID,
                difficulty: max(1, difficulty - 1),
                source: "on-device"
            ))
        }

        return Array(questions.prefix(count))
    }

    /// Token-overlap marking. Generous about wording, strict about content.
    static func gradeShortAnswer(expected: String, given: String) -> (isCorrect: Bool, feedback: String) {
        let expectedTokens = tokens(expected)
        let givenTokens = tokens(given)
        guard !expectedTokens.isEmpty else { return (false, "There's no reference answer for this one.") }
        guard !givenTokens.isEmpty else { return (false, "Nothing to mark.") }

        let overlap = expectedTokens.intersection(givenTokens)
        let coverage = Double(overlap.count) / Double(expectedTokens.count)
        let missing = expectedTokens.subtracting(givenTokens).sorted().prefix(4)

        if coverage >= 0.55 {
            return (true, "That covers it.")
        }
        if coverage >= 0.3 {
            return (false, "Partly there. You didn't mention: \(missing.joined(separator: ", ")).")
        }
        return (false, "Not quite. The key ideas are: \(expectedTokens.sorted().prefix(6).joined(separator: ", ")).")
    }

    private static func tokens(_ text: String) -> Set<String> {
        let stop: Set<String> = ["the", "a", "an", "of", "to", "and", "is", "are", "in", "on", "for", "that", "this",
                                 "with", "as", "by", "it", "be", "or", "we", "you", "can", "which", "when", "from"]
        return Set(
            text.lowercased()
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { $0.count > 2 && !stop.contains($0) }
        )
    }
}
