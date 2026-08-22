import Foundation

struct QuizQuestion: Codable, Hashable, Identifiable {
    enum Kind: String, Codable, CaseIterable, Hashable {
        case multipleChoice
        case shortAnswer
        case trueFalse
        case explain
    }

    var id: UUID = UUID()
    var kind: Kind = .multipleChoice
    var prompt: String
    var choices: [String] = []
    var correctIndex: Int?
    var correctAnswer: String = ""
    var explanation: String = ""
    var conceptIDs: [UUID] = []
    var courseID: UUID?
    var lectureID: UUID?
    /// 1 (recall) ... 5 (synthesis).
    var difficulty: Int = 2
    var source: String = "ai"
    var createdAt: Date = Date()
}

struct QuizAttempt: Codable, Hashable, Identifiable {
    struct Answer: Codable, Hashable, Identifiable {
        var id: UUID = UUID()
        var questionID: UUID
        var given: String
        var selectedIndex: Int?
        var isCorrect: Bool
        /// AI or rubric feedback for free-text answers.
        var feedback: String = ""
        var answeredAt: Date = Date()
    }

    var id: UUID = UUID()
    var title: String = "Quiz"
    var courseID: UUID?
    var questionIDs: [UUID] = []
    var answers: [Answer] = []
    var startedAt: Date = Date()
    var finishedAt: Date?
    var difficulty: Int = 2

    var score: Double {
        guard !answers.isEmpty else { return 0 }
        return Double(answers.filter(\.isCorrect).count) / Double(answers.count)
    }

    var isFinished: Bool { finishedAt != nil }
}
