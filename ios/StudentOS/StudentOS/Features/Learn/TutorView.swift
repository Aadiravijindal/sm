import SwiftUI

/// The tutor. Grounded in the student's own lectures, and honest when it is
/// working from general knowledge instead.
struct TutorView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var assistant: AssistantService
    @EnvironmentObject private var quiz: QuizService

    var conceptID: UUID?

    @State private var conversationID: UUID?
    @State private var input = ""
    @State private var topic: String = ""

    private var concept: Concept? { conceptID.flatMap { store.snapshot.knowledge.concepts[$0] } }

    private var messages: [Conversation.Message] {
        conversationID.flatMap { assistant.conversation(id: $0)?.messages } ?? []
    }

    var body: some View {
        VStack(spacing: 0) {
            if let concept {
                header(concept)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if messages.isEmpty { starters }
                        ForEach(messages) { message in
                            MessageBubble(message: message).id(message.id)
                        }
                        if assistant.isThinking {
                            HStack { ProgressView(); Text("Thinking…").font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                    .padding(16)
                }
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }

            composer
        }
        .background(Color.screenBackground)
        .navigationTitle(concept?.name ?? "Tutor")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if conversationID == nil { conversationID = assistant.newConversation(agent: .tutor) }
            topic = concept?.name ?? ""
        }
    }

    private func header(_ concept: Concept) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                MasteryDot(mastery: concept.decayedMastery(now: store.now))
                Spacer()
                if let course = store.snapshot.course(concept.courseID) {
                    Text(course.shortName).font(.caption).foregroundStyle(.secondary)
                }
            }
            let weak = store.snapshot.knowledge.weakestFoundation(of: concept.id, now: store.now)
            if !weak.isEmpty {
                Text("You're shaky on \(weak.prefix(2).map(\.name).joined(separator: " and ")) — I'll start there.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var starters: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Try").font(.caption).foregroundStyle(.secondary)
            ForEach(starterPrompts, id: \.self) { prompt in
                Button {
                    send(prompt)
                } label: {
                    Text(prompt)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card(padding: 12)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var starterPrompts: [String] {
        let name = concept?.name ?? "today's lecture"
        return [
            "Teach me everything I need to know about \(name).",
            "Quiz me on \(name), then get harder.",
            "Why am I struggling with \(name)?",
            "Explain \(name) as if I've forgotten the prerequisites."
        ]
    }

    private var composer: some View {
        HStack(spacing: 8) {
            TextField("Ask anything", text: $input, axis: .vertical)
                .lineLimit(1...4)
                .textFieldStyle(.roundedBorder)
                .onSubmit { send(input) }
            Button {
                send(input)
            } label: {
                Image(systemName: "arrow.up.circle.fill").font(.title2)
            }
            .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(12)
        .background(.bar)
    }

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let conversationID else { return }
        input = ""
        assistant.send(trimmed, conversationID: conversationID, agentOverride: .tutor)
    }
}
