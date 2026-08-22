import SwiftUI

/// "My day went sideways."
///
/// The tone here is the whole brand: no guilt, no streak broken, just a rebuilt
/// day and a plain account of what it cost.
struct RecoverySheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var situation: RecoveryPlanner.Situation?
    @State private var freeText = ""
    @State private var lostUntil: Date = Date()
    @State private var includeLostWindow = false
    @State private var result: RecoveryPlanner.Recovery?

    var body: some View {
        NavigationStack {
            Group {
                if let result {
                    resultView(result)
                } else {
                    picker
                }
            }
            .navigationTitle(result == nil ? "What happened?" : "Rebuilt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(result == nil ? "Cancel" : "Done") { dismiss() }
                }
                if result != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Undo") {
                            store.undo()
                            dismiss()
                        }
                    }
                }
            }
        }
        .onAppear { lostUntil = store.now }
    }

    private var picker: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Your schedule failed. You didn't. Tell me roughly what happened and I'll rebuild the rest of the day from now.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(RecoveryPlanner.Situation.allCases) { option in
                        Button {
                            situation = option
                            if option == .sleptLate { includeLostWindow = true }
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: option.symbol).font(.title3)
                                Text(option.title)
                                    .font(.caption)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                                    .fill(situation == option ? Color.accentColor.opacity(0.16) : Color.cardBackground)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                                    .stroke(situation == option ? Color.accentColor : .clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                if situation != nil {
                    Toggle("I lost time up to a specific point", isOn: $includeLostWindow.animation())
                        .font(.subheadline)
                    if includeLostWindow {
                        DatePicker("Back on my feet at", selection: $lostUntil, displayedComponents: [.hourAndMinute])
                            .font(.subheadline)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Or just tell me").font(.subheadline.weight(.medium))
                    TextField("I slept until 1 and haven't done anything", text: $freeText, axis: .vertical)
                        .lineLimit(2...5)
                        .textFieldStyle(.roundedBorder)
                }

                Button {
                    apply()
                } label: {
                    Text("Rebuild my day").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(situation == nil && freeText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(16)
        }
        .background(Color.screenBackground)
    }

    private func resultView(_ recovery: RecoveryPlanner.Recovery) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(recovery.message)
                    .font(.title3.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(recovery.bullets.enumerated()), id: \.offset) { _, bullet in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(.tertiary).padding(.top, 6)
                            Text(bullet).font(.subheadline)
                        }
                    }
                }
                .card()

                if let plan = recovery.plans.first {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "The rest of today")
                        let remaining = plan.blocks.filter { $0.window.end > store.now }
                        if remaining.isEmpty {
                            Text("Nothing else scheduled. Rest.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(remaining) { block in
                                BlockRow(block: block, compact: true)
                                if block.id != remaining.last?.id { Divider() }
                            }
                        }
                    }
                    .card()
                }

                if !recovery.pushedForward.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Pushed to later", subtitle: "Nothing was silently dropped")
                        ForEach(recovery.pushedForward) { item in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(.subheadline.weight(.medium))
                                Text(item.reason).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .card()
                }
            }
            .padding(16)
        }
        .background(Color.screenBackground)
    }

    private func apply() {
        var chosen = situation ?? .somethingElse
        let text = freeText.trimmingCharacters(in: .whitespacesAndNewlines)
        var until: Date? = includeLostWindow ? lostUntil : nil

        if situation == nil, !text.isEmpty {
            let parsed = NaturalLanguageParser(clock: store.clock).parse(text, now: store.now)
            if parsed.intent == .recovery,
               let raw = parsed.arguments["situation"]?.stringValue,
               let derived = RecoveryPlanner.Situation(rawValue: raw) {
                chosen = derived
            }
            if until == nil, let lost = parsed.arguments["lostUntil"]?.dateValue {
                until = lost
            }
        }

        result = store.recover(situation: chosen, note: text, lostUntil: until)
    }
}

struct PlanChangesSheet: View {
    @Environment(\.dismiss) private var dismiss
    var changes: [DayPlan.PlanChange]

    var body: some View {
        NavigationStack {
            List(changes) { change in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: symbol(for: change.kind))
                        .foregroundStyle(color(for: change.kind))
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(change.title).font(.subheadline.weight(.medium))
                        Text(change.detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("What changed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .overlay {
                if changes.isEmpty {
                    EmptyStateView(symbol: "equal.circle", title: "Nothing moved", message: "The last replan left your day exactly as it was.")
                }
            }
        }
    }

    private func symbol(for kind: DayPlan.PlanChange.Kind) -> String {
        switch kind {
        case .added: return "plus.circle"
        case .moved: return "arrow.left.arrow.right.circle"
        case .shortened: return "minus.circle"
        case .lengthened: return "plus.magnifyingglass"
        case .removed: return "xmark.circle"
        case .unchanged: return "equal.circle"
        }
    }

    private func color(for kind: DayPlan.PlanChange.Kind) -> Color {
        switch kind {
        case .added, .lengthened: return .green
        case .moved: return .blue
        case .shortened: return .orange
        case .removed: return .red
        case .unchanged: return .secondary
        }
    }
}
