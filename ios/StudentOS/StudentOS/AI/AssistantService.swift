import Foundation
import SwiftUI
import os

/// The conversation loop: route to a specialist, call the model, run its tools
/// against the real schedule, and feed the results back until it has an answer.
@MainActor
final class AssistantService: ObservableObject {
    @Published private(set) var isThinking = false
    @Published var pendingCloudConsent: PendingConsent?
    @Published var lastError: String?

    struct PendingConsent: Identifiable {
        var id = UUID()
        var text: String
        var agent: Agent
        var conversationID: UUID
        var summaryOfWhatWouldBeSent: String
    }

    private let store: AppStore
    private let logger = Logger(subsystem: "com.studentos.app", category: "Assistant")
    private var currentTask: Task<Void, Never>?

    init(store: AppStore) {
        self.store = store
    }

    // MARK: - Providers

    var cloudProvider: AIProvider? {
        let prefs = store.snapshot.preferences.ai
        guard prefs.processingLocation != .onDeviceOnly else { return nil }
        let provider = AnthropicProvider(baseURL: prefs.baseURL, defaultModel: prefs.model)
        return provider.isAvailable ? provider : nil
    }

    var onDeviceProvider: AIProvider {
        OnDeviceProvider(clock: store.clock, now: store.clock.now)
    }

    var isCloudAvailable: Bool { cloudProvider != nil }

    /// What the user is actually running right now, for the UI to be honest about.
    var activeProviderLabel: String {
        isCloudAvailable ? store.snapshot.preferences.ai.model : "On-device"
    }

    // MARK: - Conversations

    func conversation(id: UUID) -> Conversation? {
        store.snapshot.conversations.first { $0.id == id }
    }

    @discardableResult
    func newConversation(agent: Agent = .life) -> UUID {
        let conversation = Conversation(title: "New conversation", agent: agent.rawValue)
        store.mutate { $0.conversations.insert(conversation, at: 0) }
        return conversation.id
    }

    func deleteConversation(_ id: UUID) {
        store.mutate { $0.conversations.removeAll { $0.id == id } }
    }

    func cancel() {
        currentTask?.cancel()
        currentTask = nil
        isThinking = false
    }

    // MARK: - Sending

    func send(_ text: String, conversationID: UUID, agentOverride: Agent? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let parsed = NaturalLanguageParser(clock: store.clock).parse(trimmed, now: store.now)
        let agent = agentOverride ?? Agent.route(trimmed, parsedIntent: parsed.intent)

        append(.init(role: .user, text: trimmed), to: conversationID)

        // Consent gate: with "ask me first", the user sees exactly what would go.
        let prefs = store.snapshot.preferences.ai
        if prefs.processingLocation == .cloudWithConsent, isCloudAvailable, !hasConsentedThisSession {
            pendingCloudConsent = PendingConsent(
                text: trimmed,
                agent: agent,
                conversationID: conversationID,
                summaryOfWhatWouldBeSent: consentSummary()
            )
            return
        }

        run(text: trimmed, agent: agent, conversationID: conversationID)
    }

    private var hasConsentedThisSession = false

    func grantCloudConsent(remember: Bool) {
        guard let pending = pendingCloudConsent else { return }
        hasConsentedThisSession = true
        if remember {
            store.mutate { $0.preferences.ai.processingLocation = .cloudPreferred }
        }
        pendingCloudConsent = nil
        run(text: pending.text, agent: pending.agent, conversationID: pending.conversationID)
    }

    func declineCloudConsent() {
        guard let pending = pendingCloudConsent else { return }
        pendingCloudConsent = nil
        run(text: pending.text, agent: pending.agent, conversationID: pending.conversationID, forceOnDevice: true)
    }

    private func consentSummary() -> String {
        let snapshot = store.snapshot
        var parts = ["today's schedule", "your open work and deadlines"]
        if snapshot.preferences.ai.shareTranscriptsWithCloud { parts.append("lecture transcripts when you ask about them") }
        return "This sends " + parts.joined(separator: ", ") + " to \(snapshot.preferences.ai.model). It does not send your recordings, your name, or anything you haven't asked about."
    }

    // MARK: - The loop

    private func run(text: String, agent: Agent, conversationID: UUID, forceOnDevice: Bool = false) {
        currentTask?.cancel()
        isThinking = true

        currentTask = Task { [weak self] in
            guard let self else { return }
            defer { self.isThinking = false }

            var provider: AIProvider = (forceOnDevice ? nil : self.cloudProvider) ?? self.onDeviceProvider
            var hasFallenBack = forceOnDevice
            let executor = ToolExecutor(store: self.store)
            var messages: [AIMessage] = self.history(for: conversationID)
            var actions: [String] = []

            var round = 0
            while round < 5 {
                round += 1
                if Task.isCancelled { return }

                let system = Prompts.assistantSystem(
                    context: Prompts.context(snapshot: self.store.snapshot, now: self.store.now, clock: self.store.clock),
                    allowsPushback: self.store.snapshot.preferences.ai.allowsPushback,
                    verbosity: self.store.snapshot.preferences.ai.verbosity
                ) + "\n\n" + agent.brief

                let request = AIRequest(
                    system: system,
                    messages: messages.isEmpty ? [AIMessage(role: .user, text: text)] : messages,
                    tools: agent.tools,
                    maxTokens: 1500,
                    temperature: 0.3,
                    model: self.store.snapshot.preferences.ai.model
                )

                let response: AIResponse
                do {
                    response = try await provider.complete(request)
                } catch {
                    // A cloud failure must never lose the user's instruction: drop
                    // to the on-device planner and try the same turn again.
                    if !hasFallenBack {
                        self.logger.error("Cloud failed, falling back: \(error.localizedDescription, privacy: .public)")
                        provider = self.onDeviceProvider
                        hasFallenBack = true
                        continue
                    }
                    self.append(.init(role: .assistant, text: error.localizedDescription, isError: true), to: conversationID)
                    return
                }

                guard !response.toolCalls.isEmpty else {
                    let reply = response.text.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.append(
                        .init(role: .assistant, text: reply.isEmpty ? "Done." : reply, actions: actions),
                        to: conversationID
                    )
                    return
                }

                // Execute every requested tool, then hand the results back.
                var results: [AIToolResult] = []
                for call in response.toolCalls {
                    let execution = executor.execute(call)
                    if let label = execution.actionLabel { actions.append(label) }
                    results.append(AIToolResult(
                        callID: call.id,
                        content: execution.detail,
                        isError: execution.isError
                    ))
                    self.logger.debug("tool \(call.name, privacy: .public) -> \(execution.isError ? "error" : "ok", privacy: .public)")
                }

                messages.append(AIMessage(role: .assistant, text: response.text))
                messages.append(AIMessage(role: .user, text: "", toolResults: results))

                // The on-device provider composes its reply straight from tool output.
                let isLastRound = round >= 4
                if provider is OnDeviceProvider || isLastRound {
                    let summary = results.map(\.content).joined(separator: "\n\n")
                    self.append(.init(role: .assistant, text: summary, actions: actions), to: conversationID)
                    return
                }
            }
        }
    }

    private func history(for conversationID: UUID, limit: Int = 12) -> [AIMessage] {
        guard let conversation = conversation(id: conversationID) else { return [] }
        return conversation.messages
            .suffix(limit)
            .filter { $0.role == .user || $0.role == .assistant }
            .map { AIMessage(role: $0.role == .user ? .user : .assistant, text: $0.text) }
    }

    private func append(_ message: Conversation.Message, to conversationID: UUID) {
        store.mutate { snapshot in
            guard let index = snapshot.conversations.firstIndex(where: { $0.id == conversationID }) else { return }
            snapshot.conversations[index].messages.append(message)
            snapshot.conversations[index].updatedAt = Date()
            if snapshot.conversations[index].title == "New conversation", message.role == .user {
                snapshot.conversations[index].title = String(message.text.prefix(46))
            }
        }
    }
}
