import SwiftUI

/// Free-time capture: "I've got 47 minutes — what's worth doing?"
struct FreeTimeSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Double = 45

    private var suggestions: [NowEngine.Suggestion] {
        store.suggestions(forMinutes: Int(minutes))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("You have")
                            .font(.caption).foregroundStyle(.secondary).textCase(.uppercase)
                        Text(Format.minutes(Int(minutes)))
                            .font(.system(size: 40, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Slider(value: $minutes, in: 10...240, step: 5)
                        HStack {
                            ForEach([15, 30, 45, 60, 90, 120], id: \.self) { preset in
                                Button("\(preset)m") { minutes = Double(preset) }
                                    .font(.caption)
                                    .buttonStyle(.bordered)
                            }
                        }
                    }
                    .card()

                    ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
                        NavigationLink {
                            FocusSessionView(suggestion: suggestion)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(String(UnicodeScalar(UInt8(65 + min(25, index)))))
                                        .font(.caption.weight(.bold))
                                        .frame(width: 20, height: 20)
                                        .background(Theme.Palette.demand(suggestion.demand).opacity(0.18), in: Circle())
                                        .foregroundStyle(Theme.Palette.demand(suggestion.demand))
                                    Text(suggestion.title).font(.headline)
                                    Spacer()
                                    Text(Format.minutes(suggestion.estimatedMinutes))
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Text(suggestion.subtitle).font(.caption).foregroundStyle(.secondary)
                                ReasoningDisclosure(reasons: suggestion.reasons)
                            }
                            .card()
                        }
                        .buttonStyle(.plain)
                    }

                    if suggestions.isEmpty {
                        EmptyStateView(
                            symbol: "tray",
                            title: "Nothing to suggest",
                            message: "There's no open work that fits this window. Genuinely free time."
                        )
                        .card()
                    }
                }
                .padding(16)
            }
            .background(Color.screenBackground)
            .navigationTitle("Free time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
