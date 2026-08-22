import SwiftUI

/// What the app has learned about this specific person. Every line has to be
/// true, specific, and actionable — or it doesn't appear.
struct InsightsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                weekCard
                energyCard
                catchUpCard
                patternsCard
                followThroughCard
                dataCard
            }
            .padding(16)
            .padding(.bottom, 40)
        }
        .background(Color.screenBackground)
        .navigationTitle("Insights")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "This week")
            Text(store.weekPressure()).font(.subheadline)
        }
        .card()
    }

    private var energyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Your focus curve",
                subtitle: store.snapshot.energyProfile.confidence < 0.2
                    ? "Still the default — it personalises as you log sessions"
                    : "Learned from \(store.snapshot.energyProfile.hourlySamples.reduce(0, +)) logged sessions"
            )
            EnergyCurveView(
                profile: store.snapshot.energyProfile,
                highlightHour: store.clock.calendar.component(.hour, from: store.tick)
            )
            .frame(height: 90)
            HStack {
                Text("00:00").font(.caption2).foregroundStyle(.tertiary)
                Spacer()
                Text("12:00").font(.caption2).foregroundStyle(.tertiary)
                Spacer()
                Text("24:00").font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .card()
    }

    private var catchUpCard: some View {
        let plan = store.catchUpPlan()
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Catching up")
            Text(plan.message).font(.subheadline)
            if !plan.allocations.isEmpty {
                ForEach(plan.allocations) { allocation in
                    HStack {
                        Text(Format.relativeDay(allocation.date, now: store.now, calendar: store.clock.calendar))
                            .font(.caption)
                        Spacer()
                        Text("+\(Format.minutes(allocation.minutes))")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                Button("Apply this") { store.applyCatchUp() }
                    .font(.subheadline)
            }
            ForEach(Array(plan.caveats.enumerated()), id: \.offset) { _, caveat in
                Text(caveat).font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private var patternsCard: some View {
        let insights = store.insights()
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Patterns")
            if insights.isEmpty {
                Text("Not enough history yet. I'd rather say nothing than guess.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(insights) { insight in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(insight.text).font(.subheadline)
                        HStack(spacing: 6) {
                            Pill(text: insight.category, color: .secondary)
                            Text("confidence \(Int(insight.confidence * 100))%")
                                .font(.caption2).foregroundStyle(.tertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .card()
    }

    private var followThroughCard: some View {
        let rates = BehaviourLearner(clock: store.clock).completionByPartOfDay(snapshot: store.snapshot, now: store.now)
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Follow-through", subtitle: "Of what you plan, what actually happens")
            if rates.isEmpty {
                Text("Log a few sessions and this fills in.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(["Morning", "Afternoon", "Evening", "Late night"], id: \.self) { bucket in
                    if let rate = rates[bucket], rate.total > 0 {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(bucket).font(.caption)
                                Spacer()
                                Text("\(Int(rate.rate * 100))% of \(rate.total)")
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            ProgressBar(value: rate.rate, color: rate.rate < 0.5 ? Theme.Palette.risk(.high) : Theme.Palette.risk(.none))
                        }
                    }
                }
            }
        }
        .card()
    }

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Successful days", subtitle: "Did the system help you do what mattered?")
            let days = successfulDays()
            HStack {
                LabelledValue(label: "Last 30 days", value: "\(days.successful)/\(days.total)")
                LabelledValue(label: "Rate", value: days.total > 0 ? "\(Int(Double(days.successful) / Double(days.total) * 100))%" : "—")
            }
            Text("A day counts when everything important got done, or was deliberately deprioritised — not when you cleared the whole list.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .card()
    }

    private func successfulDays() -> (successful: Int, total: Int) {
        let start = store.clock.adding(days: -30, to: store.now)
        var successful = 0
        var total = 0
        for plan in store.snapshot.plans where plan.date >= start && plan.date < store.clock.startOfDay(store.now) {
            let important = plan.blocks.filter { $0.importance >= .high && $0.category.isAcademic }
            guard !important.isEmpty else { continue }
            total += 1
            let done = important.filter { $0.outcome == .completed || $0.outcome == .partiallyCompleted }.count
            let deferredDeliberately = plan.deferred.count > 0 && done >= important.count - plan.deferred.count
            if done == important.count || deferredDeliberately { successful += 1 }
        }
        return (successful, total)
    }
}
