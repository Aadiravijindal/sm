import SwiftUI

/// One conversational surface over all the specialists.
struct AssistantView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var assistant: AssistantService

    @State private var conversationID: UUID?
    @State private var input = ""
    @State private var agent: Agent = .life
    @State private var showingHistory = false

    private var messages: [Conversation.Message] {
        conversationID.flatMap { assistant.conversation(id: $0)?.messages } ?? []
    }

    var body: some View {
        VStack(spacing: 0) {
            agentBar

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if messages.isEmpty { intro }
                        ForEach(messages) { message in
                            MessageBubble(message: message).id(message.id)
                        }
                        if assistant.isThinking {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("Working on it…").font(.caption).foregroundStyle(.secondary)
                                Button("Stop") { assistant.cancel() }.font(.caption)
                            }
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
        .navigationTitle("Assistant")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { showingHistory = true } label: { Image(systemName: "clock.arrow.circlepath") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { conversationID = assistant.newConversation(agent: agent) } label: {
                    Image(systemName: "square.and.pencil")
                }
            }
        }
        .sheet(isPresented: $showingHistory) {
            ConversationHistoryView(selected: $conversationID)
        }
        .onAppear {
            if conversationID == nil {
                conversationID = store.snapshot.conversations.first?.id ?? assistant.newConversation(agent: agent)
            }
        }
    }

    private var agentBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Agent.allCases) { option in
                    Button {
                        agent = option
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: option.symbol).font(.caption2)
                            Text(option.title).font(.caption)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(agent == option ? Color.accentColor.opacity(0.18) : Color.cardBackground, in: Capsule())
                        .foregroundStyle(agent == option ? Color.accentColor : Color.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(agent.blurb).font(.headline)
                Text("Running on \(assistant.activeProviderLabel).")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .card()

            ForEach(examples, id: \.self) { example in
                Button {
                    send(example)
                } label: {
                    Text(example)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card(padding: 12)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var examples: [String] {
        switch agent {
        case .life:
            return [
                "I slept about 4 hours. Don't schedule anything heavy before lunch.",
                "I only have 40 minutes. What should I do?",
                "Why is this week so bad?"
            ]
        case .scheduler:
            return [
                "Going out with friends 7 till 11.",
                "I have a dentist appointment Friday at 4.",
                "Move everything that isn't important."
            ]
        case .planner:
            return [
                "CS project due September 4, I haven't started.",
                "I have an exam next Thursday. Plan my preparation.",
                "Break my essay into stages."
            ]
        case .academic:
            return [
                "Summarise everything I've learned in operating systems.",
                "What am I weakest at?",
                "What's examinable next week?"
            ]
        case .lecture:
            return [
                "What did the lecturer say about normalisation?",
                "Find where we covered integration by parts.",
                "What did I miss on Tuesday?"
            ]
        case .tutor:
            return [
                "Teach me everything I need for tomorrow's lecture.",
                "Quiz me on the stuff I'm weakest at.",
                "Why am I struggling with integration?"
            ]
        }
    }

    private var composer: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 8) {
                TextField("Tell me what's happened", text: $input, axis: .vertical)
                    .lineLimit(1...5)
                    .textFieldStyle(.plain)
                    .padding(10)
                    .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 18))
                Button {
                    send(input)
                } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.title2)
                }
                .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || assistant.isThinking)
            }
            .padding(12)
        }
        .background(.bar)
        .sheet(item: $assistant.pendingCloudConsent) { pending in
            CloudConsentSheet(pending: pending)
        }
    }

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if conversationID == nil { conversationID = assistant.newConversation(agent: agent) }
        guard let conversationID else { return }
        input = ""
        assistant.send(trimmed, conversationID: conversationID, agentOverride: agent)
    }
}

struct MessageBubble: View {
    var message: Conversation.Message

    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 40) }
            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 6) {
                Text(message.text)
                    .font(.subheadline)
                    .foregroundStyle(message.isError ? Color.red : Color.primary)
                    .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
                if !message.actions.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(message.actions.uniqued(), id: \.self) { action in
                            Pill(text: action, color: .accentColor, symbol: "checkmark")
                        }
                    }
                }
            }
            .padding(12)
            .background(
                message.role == .user ? Color.accentColor.opacity(0.14) : Color.cardBackground,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            if message.role != .user { Spacer(minLength: 40) }
        }
    }
}

struct ConversationHistoryView: View {
    @EnvironmentObject private var assistant: AssistantService
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Binding var selected: UUID?

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.snapshot.conversations) { conversation in
                    Button {
                        selected = conversation.id
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(conversation.title).font(.subheadline.weight(.medium))
                            Text("\(conversation.messages.count) messages · \(Format.dayLabel(conversation.updatedAt))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { offsets in
                    for index in offsets {
                        assistant.deleteConversation(store.snapshot.conversations[index].id)
                    }
                }
            }
            .navigationTitle("Conversations")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .overlay {
                if store.snapshot.conversations.isEmpty {
                    EmptyStateView(symbol: "bubble.left", title: "No conversations yet", message: "Anything you tell the assistant is stored on your device.")
                }
            }
        }
    }
}

struct CloudConsentSheet: View {
    @EnvironmentObject private var assistant: AssistantService
    @Environment(\.dismiss) private var dismiss
    var pending: AssistantService.PendingConsent
    @State private var remember = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Send this to the cloud?").font(.title3.weight(.semibold))
                Text(pending.summaryOfWhatWouldBeSent).font(.subheadline).foregroundStyle(.secondary)
                Text("“\(pending.text)”").font(.subheadline).italic().card()
                Toggle("Don't ask again this semester", isOn: $remember)
                Spacer()
                Button {
                    assistant.grantCloudConsent(remember: remember)
                    dismiss()
                } label: { Text("Send").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent)

                Button {
                    assistant.declineCloudConsent()
                    dismiss()
                } label: { Text("Keep it on-device").frame(maxWidth: .infinity) }
                .buttonStyle(.bordered)
            }
            .padding(20)
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium])
    }
}
