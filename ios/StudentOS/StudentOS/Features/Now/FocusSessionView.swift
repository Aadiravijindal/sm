import SwiftUI
import Combine

/// A running work session. Its only job is to make logging reality effortless,
/// because everything the app learns depends on that.
struct FocusSessionView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let suggestion: NowEngine.Suggestion

    @State private var startedAt = Date()
    @State private var elapsed: TimeInterval = 0
    @State private var running = true
    @State private var showingLog = false
    @State private var quality: Double = 0.7
    @State private var reviewIndex = 0

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 6) {
                    Text(suggestion.title)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)
                    Text(suggestion.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 12)

                ZStack {
                    Circle()
                        .stroke(Theme.Palette.demand(suggestion.demand).opacity(0.16), lineWidth: 14)
                    Circle()
                        .trim(from: 0, to: min(1, elapsed / Double(max(60, suggestion.estimatedMinutes * 60))))
                        .stroke(Theme.Palette.demand(suggestion.demand), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: elapsed)
                    VStack(spacing: 2) {
                        Text(timeString)
                            .font(.system(size: 42, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text("of \(Format.minutes(suggestion.estimatedMinutes))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 220, height: 220)

                HStack(spacing: 12) {
                    Button {
                        running.toggle()
                    } label: {
                        Label(running ? "Pause" : "Resume", systemImage: running ? "pause.fill" : "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        running = false
                        showingLog = true
                    } label: {
                        Label("Finish", systemImage: "checkmark")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 16)

                if !suggestion.reviewItemIDs.isEmpty {
                    reviewDeck
                }

                if !suggestion.reasons.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionHeader(title: "Why this")
                        ForEach(Array(suggestion.reasons.enumerated()), id: \.offset) { _, reason in
                            Text("• \(reason)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .card()
                    .padding(.horizontal, 16)
                }
            }
            .padding(.bottom, 40)
        }
        .background(Color.screenBackground)
        .navigationTitle("Focus")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(timer) { _ in if running { elapsed += 1 } }
        .sheet(isPresented: $showingLog) { logSheet }
    }

    private var timeString: String {
        let total = Int(elapsed)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    // MARK: - Review deck

    @ViewBuilder
    private var reviewDeck: some View {
        let items = suggestion.reviewItemIDs.compactMap { store.snapshot.reviewItem($0) }
        if reviewIndex < items.count {
            let item = items[reviewIndex]
            let concept = store.snapshot.knowledge.concepts[item.conceptID]
            VStack(alignment: .leading, spacing: 12) {
                Text("Review \(reviewIndex + 1) of \(items.count)")
                    .font(.caption).foregroundStyle(.secondary)
                Text(concept?.name ?? "Concept")
                    .font(.title3.weight(.semibold))
                if let summary = concept?.summary, !summary.isEmpty {
                    Text(summary).font(.subheadline).foregroundStyle(.secondary)
                }
                Text("How well did you recall that?").font(.caption).foregroundStyle(.secondary)
                HStack {
                    ForEach(0...5, id: \.self) { grade in
                        Button("\(grade)") {
                            store.gradeReview(item.id, grade: grade)
                            withAnimation { reviewIndex += 1 }
                        }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                    }
                }
                Text("0 = blank, 5 = instant")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
            .card()
            .padding(.horizontal, 16)
        } else if !items.isEmpty {
            Label("Review finished — intervals updated.", systemImage: "checkmark.circle")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
        }
    }

    // MARK: - Logging

    private var logSheet: some View {
        NavigationStack {
            Form {
                Section("Time") {
                    LabeledContent("Worked", value: Format.minutes(max(1, Int(elapsed / 60))))
                }
                Section("How did it go?") {
                    Slider(value: $quality, in: 0...1, step: 0.1)
                    Text(qualityLabel).font(.caption).foregroundStyle(.secondary)
                    Text("This is what teaches me when you actually focus well. It is never shown to anyone.")
                        .font(.caption2).foregroundStyle(.tertiary)
                }
                if let workID = suggestion.workItemID, let item = store.snapshot.workItem(workID) {
                    Section("Remaining") {
                        LabeledContent("Estimate left", value: Format.minutes(max(0, item.rawRemainingMinutes - Int(elapsed / 60))))
                        Button("Mark the whole thing done") {
                            store.completeWorkItem(workID)
                            finish(logMinutes: false)
                        }
                    }
                }
            }
            .navigationTitle("Log it")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard") { showingLog = false; running = true }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { finish(logMinutes: true) }
                }
            }
        }
    }

    private var qualityLabel: String {
        switch quality {
        case ..<0.25: return "Barely there"
        case ..<0.5: return "Distracted"
        case ..<0.75: return "Decent"
        default: return "Genuinely focused"
        }
    }

    private func finish(logMinutes: Bool) {
        let minutes = max(1, Int(elapsed / 60))
        if logMinutes, let workID = suggestion.workItemID {
            store.logWork(workItemID: workID, minutes: minutes, quality: quality)
        } else if logMinutes {
            store.mutate { snapshot in
                snapshot.reality.append(RealityEntry(
                    kind: suggestion.isRest ? .idle : .worked,
                    window: TimeWindow(start: startedAt, end: startedAt.addingTimeInterval(elapsed)),
                    note: suggestion.title,
                    quality: quality
                ))
            }
        }
        showingLog = false
        dismiss()
    }
}
