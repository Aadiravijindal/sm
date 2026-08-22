import SwiftUI
import AVFoundation

/// Lecture intelligence: the summary, what the lecturer stressed, the open
/// questions, and a searchable transcript with jump-to-timestamp playback.
struct LectureDetailView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var pipeline: LecturePipeline
    var lectureID: UUID

    @State private var tab: Tab = .notes
    @State private var search = ""
    @State private var player: AVAudioPlayer?
    @State private var showingQuiz = false
    @State private var error: String?

    enum Tab: String, CaseIterable, Identifiable {
        case notes = "Notes", transcript = "Transcript", concepts = "Concepts"
        var id: String { rawValue }
    }

    private var lecture: Lecture? { store.snapshot.lecture(lectureID) }

    var body: some View {
        VStack(spacing: 0) {
            Picker("View", selection: $tab) {
                ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let lecture {
                        switch tab {
                        case .notes: notesSection(lecture)
                        case .transcript: transcriptSection(lecture)
                        case .concepts: conceptsSection(lecture)
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
        }
        .background(Color.screenBackground)
        .navigationTitle(lecture?.title ?? "Lecture")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showingQuiz = true } label: { Label("Quiz me on this", systemImage: "questionmark.circle") }
                    Button { Task { await pipeline.reanalyse(lectureID: lectureID) } } label: {
                        Label("Re-analyse", systemImage: "arrow.clockwise")
                    }
                    if lecture?.hasAudio == true {
                        Button(role: .destructive) { deleteAudio() } label: {
                            Label("Delete the audio", systemImage: "trash")
                        }
                    }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $showingQuiz) {
            QuizView(courseID: lecture?.courseID, conceptIDs: [], lectureID: lectureID)
        }
        .onDisappear { player?.stop() }
    }

    // MARK: - Notes

    @ViewBuilder
    private func notesSection(_ lecture: Lecture) -> some View {
        if let notes = lecture.notes {
            VStack(alignment: .leading, spacing: 8) {
                Text("TL;DR").font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                Text(notes.summary.isEmpty ? "No summary was produced." : notes.summary)
                    .font(.subheadline)
                if !notes.generatedBy.isEmpty {
                    Text("Generated \(notes.generatedBy)").font(.caption2).foregroundStyle(.tertiary)
                }
            }
            .card()

            if !notes.professorEmphasis.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "What they stressed", subtitle: "Usually the examinable part")
                    ForEach(notes.professorEmphasis) { emphasis in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("“\(emphasis.quote)”").font(.subheadline).italic()
                            HStack {
                                Text(emphasis.reason).font(.caption).foregroundStyle(.secondary)
                                if let timestamp = emphasis.timestamp {
                                    Button(timeLabel(timestamp)) { play(at: timestamp) }
                                        .font(.caption)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .card()
            }

            if !notes.outline.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Outline")
                    ForEach(Array(notes.outline.enumerated()), id: \.offset) { index, item in
                        Text("\(index + 1). \(item)").font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .card()
            }

            if !notes.keyPoints.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Key points")
                    ForEach(notes.keyPoints) { point in
                        HStack(alignment: .top, spacing: 6) {
                            Text("•").foregroundStyle(.tertiary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(point.text).font(.subheadline)
                                if let timestamp = point.timestamp {
                                    Button(timeLabel(timestamp)) { play(at: timestamp) }.font(.caption2)
                                }
                            }
                        }
                    }
                }
                .card()
            }

            if !notes.definitions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Definitions")
                    ForEach(notes.definitions.sorted(by: { $0.key < $1.key }), id: \.key) { term, definition in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(term).font(.subheadline.weight(.semibold))
                            Text(definition).font(.subheadline).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .card()
            }

            if !notes.openQuestions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Questions you should be able to answer")
                    ForEach(notes.openQuestions) { question in
                        Text("• \(question.question)").font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .card()
            }

            if !notes.actionItems.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "They asked you to")
                    ForEach(Array(notes.actionItems.enumerated()), id: \.offset) { _, item in
                        HStack {
                            Text("• \(item)").font(.subheadline)
                            Spacer()
                            Button("Add task") { addTask(item, lecture: lecture) }
                                .font(.caption)
                        }
                    }
                }
                .card()
            }

            if !notes.userNotes.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Your notes")
                    Text(notes.userNotes).font(.subheadline)
                }
                .card()
            }

            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "Revision")
                Text("Suggested: \(Format.minutes(notes.suggestedRevisionMinutes)). Reviews for this material are already in your schedule.")
                    .font(.subheadline).foregroundStyle(.secondary)
                let items = store.snapshot.reviewItems.filter { $0.lectureID == lecture.id }
                if let next = items.min(by: { $0.dueDate < $1.dueDate }) {
                    Text("Next review \(Format.relativeDay(next.dueDate, now: store.now, calendar: store.clock.calendar)).")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .card()
        } else {
            EmptyStateView(
                symbol: "waveform",
                title: "No notes yet",
                message: pipeline.stage == .idle ? "This lecture hasn't been processed." : pipeline.stage.label
            )
            .card()
        }
    }

    // MARK: - Transcript

    @ViewBuilder
    private func transcriptSection(_ lecture: Lecture) -> some View {
        if let transcript = lecture.transcript {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Search this lecture", text: $search)
                    .textFieldStyle(.roundedBorder)
                if lecture.hasAudio {
                    Text("Audio is stored encrypted on this device.")
                        .font(.caption2).foregroundStyle(.tertiary)
                } else if lecture.audioDeletedAt != nil {
                    Text("The audio was deleted under your retention policy. The transcript remains.")
                        .font(.caption2).foregroundStyle(.tertiary)
                }
            }
            .card()

            let segments = search.isEmpty ? transcript.segments : transcript.search(search)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(segments) { segment in
                    Button {
                        play(at: segment.start)
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Text(timeLabel(segment.start))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 48, alignment: .leading)
                            Text(segment.text).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .buttonStyle(.plain)
                }
                if segments.isEmpty {
                    Text("Nothing matches “\(search)”.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .card()
        } else {
            EmptyStateView(symbol: "text.quote", title: "No transcript", message: "This lecture hasn't been transcribed.")
                .card()
        }
    }

    // MARK: - Concepts

    @ViewBuilder
    private func conceptsSection(_ lecture: Lecture) -> some View {
        let names = lecture.notes?.conceptNames ?? []
        let concepts = names.compactMap { store.snapshot.knowledge.concept(named: $0) }
        if concepts.isEmpty {
            EmptyStateView(symbol: "circle.hexagongrid", title: "No concepts yet", message: "Concepts appear once the lecture has been analysed.")
                .card()
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(concepts) { concept in
                    NavigationLink { ConceptDetailView(conceptID: concept.id) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(concept.name).font(.subheadline.weight(.medium))
                                let prereqs = store.snapshot.knowledge.prerequisites(of: concept.id)
                                if !prereqs.isEmpty {
                                    Text("Builds on \(prereqs.prefix(2).map(\.name).joined(separator: ", "))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text("\(Int(concept.decayedMastery(now: store.now) * 100))%")
                                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    Divider()
                }
            }
            .card()
        }
    }

    // MARK: - Helpers

    private func timeLabel(_ seconds: Double) -> String {
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func play(at seconds: Double) {
        guard let lecture, let filename = lecture.audioFilename else { return }
        do {
            if player == nil {
                let url = try store.media.decryptedCopyForPlayback(filename)
                player = try AVAudioPlayer(contentsOf: url)
                player?.prepareToPlay()
            }
            player?.currentTime = seconds
            player?.play()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func deleteAudio() {
        guard let lecture, let filename = lecture.audioFilename else { return }
        player?.stop()
        player = nil
        store.media.delete(filename)
        store.mutate { snapshot in
            guard let index = snapshot.lectures.firstIndex(where: { $0.id == lecture.id }) else { return }
            snapshot.lectures[index].audioFilename = nil
            snapshot.lectures[index].audioDeletedAt = Date()
        }
    }

    private func addTask(_ text: String, lecture: Lecture) {
        var constraints = ConstraintSet()
        constraints.importance = .normal
        constraints.demand = .medium
        store.addWorkItem(WorkItem(
            title: text,
            category: .study,
            constraints: constraints,
            estimatedMinutes: 45,
            courseID: lecture.courseID,
            createdAt: store.now
        ))
    }
}
