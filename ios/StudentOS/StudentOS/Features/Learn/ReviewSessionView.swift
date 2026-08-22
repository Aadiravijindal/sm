import SwiftUI

/// A spaced-repetition sitting. Deliberately spartan: prompt, self-grade, next.
struct ReviewSessionView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var items: [ReviewItem]

    @State private var index = 0
    @State private var revealed = false
    @State private var graded: [Int] = []

    private var current: ReviewItem? { items[safe: index] }
    private var concept: Concept? { current.flatMap { store.snapshot.knowledge.concepts[$0.conceptID] } }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                ProgressBar(value: Double(index) / Double(max(1, items.count)))
                    .padding(.horizontal, 16)

                if let concept {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 6) {
                                if let course = store.snapshot.course(concept.courseID) {
                                    Text(course.shortName).font(.caption).foregroundStyle(.secondary)
                                }
                                Text(concept.name).font(.title2.weight(.semibold))
                                Text("Recall what this means and where it's used, then reveal.")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            .card()

                            if revealed {
                                VStack(alignment: .leading, spacing: 10) {
                                    if !concept.summary.isEmpty {
                                        Text(concept.summary).font(.subheadline)
                                    } else {
                                        Text("No stored definition — grade yourself on what you recalled.")
                                            .font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    let prereqs = store.snapshot.knowledge.prerequisites(of: concept.id)
                                    if !prereqs.isEmpty {
                                        Text("Rests on: \(prereqs.map(\.name).joined(separator: ", "))")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    if let lecture = concept.lectureIDs.compactMap({ store.snapshot.lecture($0) }).first,
                                       let notes = lecture.notes {
                                        ForEach(notes.keyPoints.filter { $0.text.localizedCaseInsensitiveContains(concept.name) }.prefix(2)) { point in
                                            Text("• \(point.text)").font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .card()
                            }
                        }
                        .padding(16)
                    }

                    Spacer(minLength: 0)

                    if revealed {
                        VStack(spacing: 8) {
                            Text("How well did you recall it?").font(.caption).foregroundStyle(.secondary)
                            HStack(spacing: 6) {
                                ForEach(0...5, id: \.self) { grade in
                                    Button("\(grade)") { record(grade) }
                                        .frame(maxWidth: .infinity)
                                        .buttonStyle(.bordered)
                                }
                            }
                            Text("0 blank · 3 shaky · 5 instant").font(.caption2).foregroundStyle(.tertiary)
                        }
                        .padding(16)
                    } else {
                        Button {
                            withAnimation { revealed = true }
                        } label: {
                            Text("Reveal").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .padding(16)
                    }
                } else {
                    summary
                }
            }
            .background(Color.screenBackground)
            .navigationTitle("Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .principal) {
                    if !items.isEmpty && index < items.count {
                        Text("\(index + 1) of \(items.count)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var summary: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle").font(.largeTitle).foregroundStyle(.green)
            Text("Review done").font(.headline)
            if !graded.isEmpty {
                let average = Double(graded.reduce(0, +)) / Double(graded.count)
                Text("Average recall \(String(format: "%.1f", average))/5 across \(graded.count) topics.")
                    .font(.subheadline).foregroundStyle(.secondary)
                let weak = graded.filter { $0 < 3 }.count
                if weak > 0 {
                    Text("\(weak) will come back sooner.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Button("Done") { dismiss() }.buttonStyle(.borderedProminent)
        }
        .frame(maxHeight: .infinity)
        .padding(24)
    }

    private func record(_ grade: Int) {
        guard let current else { return }
        store.gradeReview(current.id, grade: grade)
        graded.append(grade)
        withAnimation {
            revealed = false
            index += 1
        }
    }
}
