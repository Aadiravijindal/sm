import SwiftUI

/// The signature screen: one answer to "what should I do right now?", with the
/// reasoning, the alternatives, and a way out when the day has collapsed.
struct NowView: View {
    @EnvironmentObject private var store: AppStore
    @Binding var showingRecovery: Bool
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable {
        case freeTime, changes
        var id: String { rawValue }
    }

    private var state: NowEngine.NowState { store.nowState }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if let block = state.currentBlock {
                    CurrentBlockCard(block: block)
                } else {
                    recommendation
                }
                alternatives
                nextUp
                risks
                recoveryButton
            }
            .padding(16)
            .padding(.bottom, 40)
        }
        .background(Color.screenBackground)
        .navigationTitle(greeting)
        .navigationBarTitleDisplayMode(.large)
        .refreshable { store.replan(reason: "pull to refresh") }
        .sheet(item: $sheet) { destination in
            switch destination {
            case .freeTime: FreeTimeSheet()
            case .changes: PlanChangesSheet(changes: store.lastReplanChanges)
            }
        }
    }

    private var greeting: String {
        let hour = store.clock.calendar.component(.hour, from: store.tick)
        let name = store.snapshot.preferences.profile.name
        let base: String
        switch hour {
        case 0..<5: base = "Still up"
        case 5..<12: base = "Morning"
        case 12..<18: base = "Afternoon"
        default: base = "Evening"
        }
        return name.isEmpty ? base : "\(base), \(name)"
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Format.clock(store.tick, calendar: store.clock.calendar))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Spacer()
                ModeBadge(mode: state.mode)
            }
            Text(state.headline)
                .font(.title3.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)

            if !state.modeReasons.isEmpty {
                ReasoningDisclosure(reasons: state.modeReasons, label: "Why this mode?")
            }

            if state.sleepDebtMinutes > 60 {
                Label(
                    "Carrying \(Format.minutes(state.sleepDebtMinutes)) of sleep debt — I've reduced today's load.",
                    systemImage: "moon.zzz"
                )
                .font(.caption)
                .foregroundStyle(Theme.Palette.mode(.exhausted))
            }

            if !store.lastReplanChanges.isEmpty {
                Button {
                    sheet = .changes
                } label: {
                    Label("\(store.lastReplanChanges.count) change\(store.lastReplanChanges.count == 1 ? "" : "s") to today", systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption)
                }
            }
        }
        .card()
    }

    @ViewBuilder
    private var recommendation: some View {
        if let best = state.suggestions.first {
            VStack(alignment: .leading, spacing: 12) {
                Text("Best use of this time")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)

                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(best.title).font(.title3.weight(.semibold))
                        Text(best.subtitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(Format.minutes(best.estimatedMinutes))
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(Theme.Palette.demand(best.demand))
                }

                ReasoningDisclosure(reasons: best.reasons)

                HStack {
                    NavigationLink {
                        FocusSessionView(suggestion: best)
                    } label: {
                        Label(best.isRest ? "Start a break" : "Start", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        sheet = .freeTime
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("I have a different amount of time")
                }
            }
            .card()
        } else {
            EmptyStateView(
                symbol: "checkmark.circle",
                title: "Nothing needs you right now",
                message: "No open work is urgent enough to claim this time. That's a real answer, not a gap.",
                actionTitle: "Add something",
                action: { sheet = .freeTime }
            )
            .card()
        }
    }

    @ViewBuilder
    private var alternatives: some View {
        let others = Array(state.suggestions.dropFirst().prefix(3))
        if !others.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Or you could")
                ForEach(others) { suggestion in
                    NavigationLink {
                        FocusSessionView(suggestion: suggestion)
                    } label: {
                        HStack {
                            Image(systemName: suggestion.demand.symbol)
                                .foregroundStyle(Theme.Palette.demand(suggestion.demand))
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(suggestion.title).font(.subheadline.weight(.medium))
                                Text(suggestion.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Format.minutes(suggestion.estimatedMinutes))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    if suggestion.id != others.last?.id { Divider() }
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private var nextUp: some View {
        let upcoming = (store.todayPlan?.blocks ?? [])
            .filter { $0.window.start > store.tick && $0.category != .buffer }
            .sorted { $0.window.start < $1.window.start }
            .prefix(4)
        if !upcoming.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Later today", subtitle: store.todayPlan?.summary)
                ForEach(Array(upcoming)) { block in
                    BlockRow(block: block, compact: true)
                    if block.id != upcoming.last?.id { Divider() }
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private var risks: some View {
        let risky = store.riskAssessments().filter { $0.level >= .high }.prefix(2)
        if !risky.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "At risk")
                ForEach(Array(risky)) { assessment in
                    NavigationLink {
                        RiskDetailView(assessment: assessment)
                    } label: {
                        RiskRow(assessment: assessment)
                    }
                    .buttonStyle(.plain)
                }
            }
            .card()
        }
    }

    private var recoveryButton: some View {
        Button {
            showingRecovery = true
        } label: {
            HStack {
                Image(systemName: "arrow.triangle.2.circlepath")
                VStack(alignment: .leading, spacing: 2) {
                    Text("My day went sideways").font(.subheadline.weight(.medium))
                    Text("Rebuild everything from right now").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
            .card()
        }
        .buttonStyle(.plain)
    }
}

struct CurrentBlockCard: View {
    @EnvironmentObject private var store: AppStore
    var block: ScheduleBlock

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Happening now")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                Spacer()
                DemandBadge(demand: block.demand)
            }
            Text(block.title).font(.title3.weight(.semibold))
            Text("\(Format.range(block.window, calendar: store.clock.calendar)) · \(Format.minutes(block.minutes))")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            let elapsed = max(0, store.tick.timeIntervalSince(block.window.start) / 60)
            ProgressBar(value: elapsed / Double(max(1, block.minutes)), color: Theme.Palette.demand(block.demand))

            ReasoningDisclosure(reasons: block.rationale)

            HStack {
                if let workID = block.workItemID {
                    NavigationLink {
                        FocusSessionView(suggestion: NowEngine.Suggestion(
                            title: block.title,
                            subtitle: block.demand.title,
                            estimatedMinutes: block.minutes,
                            demand: block.demand,
                            category: block.category,
                            courseID: block.courseID,
                            workItemID: workID,
                            reasons: block.rationale
                        ))
                    } label: {
                        Label("Focus", systemImage: "timer").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                Button {
                    store.setBlockOutcome(block.id, outcome: .completed, completedMinutes: block.minutes)
                } label: {
                    Label("Done", systemImage: "checkmark").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Button {
                    store.setBlockOutcome(block.id, outcome: .skipped)
                } label: {
                    Label("Skip", systemImage: "forward.fill")
                }
                .buttonStyle(.bordered)
            }
        }
        .card()
    }
}

struct RiskRow: View {
    @EnvironmentObject private var store: AppStore
    var assessment: RiskEngine.Assessment

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(Theme.Palette.risk(assessment.level))
                .frame(width: 8, height: 8)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 3) {
                Text(assessment.title).font(.subheadline.weight(.medium))
                Text(assessment.reasons.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                if let recommendation = assessment.recommendation {
                    Text(recommendation)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.Palette.risk(assessment.level))
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
        }
    }
}
