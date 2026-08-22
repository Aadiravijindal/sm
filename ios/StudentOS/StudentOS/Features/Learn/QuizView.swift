import SwiftUI

struct QuizView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var quiz: QuizService
    @Environment(\.dismiss) private var dismiss

    var courseID: UUID?
    var conceptIDs: [UUID]
    var lectureID: UUID?

    @State private var questions: [QuizQuestion] = []
    @State private var attemptID: UUID?
    @State private var index = 0
    @State private var difficulty = 2
    @State private var selected: Int?
    @State private var typed = ""
    @State private var feedback: QuizAttempt.Answer?
    @State private var answers: [QuizAttempt.Answer] = []
    @State private var marking = false

    private var current: QuizQuestion? { questions[safe: index] }

    var body: some View {
        NavigationStack {
            Group {
                if questions.isEmpty {
                    setup
                } else if let current {
                    question(current)
                } else {
                    results
                }
            }
            .background(Color.screenBackground)
            .navigationTitle("Quiz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                if !questions.isEmpty && current != nil {
                    ToolbarItem(placement: .principal) {
                        Text("\(index + 1) of \(questions.count)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: - Setup

    private var setup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Questions come from your own lectures and notes — nothing you haven't covered.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text("Difficulty").font(.subheadline.weight(.medium))
                    Picker("Difficulty", selection: $difficulty) {
                        Text("Recall").tag(1)
                        Text("Apply").tag(3)
                        Text("Synthesise").tag(5)
                    }
                    .pickerStyle(.segmented)
                }
                .card()

                Button {
                    Task { await load() }
                } label: {
                    Label("Start", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(quiz.isGenerating)

                Button {
                    Task {
                        questions = await quiz.generateForWeakest(count: 8, difficulty: difficulty)
                        startAttempt()
                    }
                } label: {
                    Label("Quiz me on my weak spots", systemImage: "target").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(quiz.isGenerating)

                if quiz.isGenerating { ProgressView("Writing questions…").frame(maxWidth: .infinity) }
                if let error = quiz.lastError {
                    Text(error).font(.caption).foregroundStyle(.secondary).card()
                }
            }
            .padding(16)
        }
    }

    // MARK: - Question

    private func question(_ question: QuizQuestion) -> some View {
        VStack(spacing: 0) {
            ProgressBar(value: Double(index) / Double(max(1, questions.count))).padding(.horizontal, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Pill(text: "Level \(question.difficulty)", color: .accentColor)
                        Text(question.prompt).font(.title3.weight(.medium))
                    }
                    .card()

                    switch question.kind {
                    case .multipleChoice, .trueFalse:
                        VStack(spacing: 8) {
                            ForEach(Array(question.choices.enumerated()), id: \.offset) { choiceIndex, choice in
                                Button {
                                    guard feedback == nil else { return }
                                    selected = choiceIndex
                                } label: {
                                    HStack(alignment: .top) {
                                        Image(systemName: selected == choiceIndex ? "largecircle.fill.circle" : "circle")
                                        Text(choice).frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .font(.subheadline)
                                    .card(padding: 12)
                                }
                                .buttonStyle(.plain)
                                .opacity(feedback != nil && question.correctIndex != choiceIndex && selected != choiceIndex ? 0.5 : 1)
                            }
                        }
                    case .shortAnswer, .explain:
                        TextField("Your answer", text: $typed, axis: .vertical)
                            .lineLimit(3...10)
                            .textFieldStyle(.roundedBorder)
                            .disabled(feedback != nil)
                    }

                    if let feedback {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(
                                feedback.isCorrect ? "Correct" : "Not quite",
                                systemImage: feedback.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill"
                            )
                            .font(.headline)
                            .foregroundStyle(feedback.isCorrect ? Color.green : Color.orange)
                            if !feedback.feedback.isEmpty { Text(feedback.feedback).font(.subheadline) }
                            if !question.explanation.isEmpty && question.explanation != feedback.feedback {
                                Text(question.explanation).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .card()
                    }
                }
                .padding(16)
            }

            HStack {
                if feedback == nil {
                    Button {
                        Task { await submit(question) }
                    } label: {
                        Text(marking ? "Marking…" : "Answer").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(marking || (question.kind == .multipleChoice || question.kind == .trueFalse ? selected == nil : typed.trimmingCharacters(in: .whitespaces).isEmpty))
                } else {
                    Button {
                        advance()
                    } label: {
                        Text(index + 1 >= questions.count ? "See results" : "Next").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(16)
        }
    }

    // MARK: - Results

    private var results: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                let correct = answers.filter(\.isCorrect).count
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(correct) of \(answers.count)").font(.system(size: 40, weight: .semibold, design: .rounded))
                    Text(verdict(correct: correct, total: answers.count)).font(.subheadline).foregroundStyle(.secondary)
                }
                .card()

                let missed = answers.filter { !$0.isCorrect }.compactMap { store.snapshot.quizQuestion($0.questionID) }
                if !missed.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Worth another look")
                        ForEach(missed) { question in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(question.prompt).font(.subheadline)
                                if !question.explanation.isEmpty {
                                    Text(question.explanation).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .card()
                }

                Button {
                    Task {
                        difficulty = min(5, difficulty + 1)
                        await reset()
                    }
                } label: {
                    Label("Harder", systemImage: "arrow.up").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button("Done") { dismiss() }.buttonStyle(.borderedProminent).frame(maxWidth: .infinity)
            }
            .padding(16)
        }
    }

    private func verdict(correct: Int, total: Int) -> String {
        guard total > 0 else { return "" }
        let ratio = Double(correct) / Double(total)
        switch ratio {
        case 1: return "Clean sweep. Try a harder level."
        case 0.75...: return "Solid. The gaps are narrow and specific."
        case 0.5...: return "Half there. The misses are in your knowledge map now, and will come back sooner."
        default: return "This needs another pass. I've moved these topics up your revision schedule."
        }
    }

    // MARK: - Actions

    private func load() async {
        questions = await quiz.generate(
            courseID: courseID, conceptIDs: conceptIDs, lectureID: lectureID,
            difficulty: difficulty, count: 8
        )
        startAttempt()
    }

    private func reset() async {
        answers = []
        index = 0
        selected = nil
        typed = ""
        feedback = nil
        await load()
    }

    private func startAttempt() {
        guard !questions.isEmpty else { return }
        let attempt = QuizAttempt(
            title: "Quiz",
            courseID: courseID,
            questionIDs: questions.map(\.id),
            startedAt: store.now,
            difficulty: difficulty
        )
        attemptID = attempt.id
        store.mutate { $0.quizAttempts.append(attempt) }
    }

    private func submit(_ question: QuizQuestion) async {
        marking = true
        defer { marking = false }
        let answer = await quiz.mark(question: question, answer: typed, selectedIndex: selected)
        feedback = answer
        answers.append(answer)
        if let attemptID { store.recordQuizAnswer(attemptID: attemptID, answer: answer) }
    }

    private func advance() {
        selected = nil
        typed = ""
        feedback = nil
        withAnimation { index += 1 }
        if index >= questions.count, let attemptID {
            store.mutate { snapshot in
                guard let idx = snapshot.quizAttempts.firstIndex(where: { $0.id == attemptID }) else { return }
                snapshot.quizAttempts[idx].finishedAt = Date()
            }
        }
    }
}
