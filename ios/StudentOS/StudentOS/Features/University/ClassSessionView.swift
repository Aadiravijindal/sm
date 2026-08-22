import SwiftUI
import UniformTypeIdentifiers

/// Recording a class. Explicit start, unmissable indicator, and a clear
/// statement of where the audio goes.
struct ClassSessionView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var recorder: AudioRecorder
    @EnvironmentObject private var pipeline: LecturePipeline
    @Environment(\.dismiss) private var dismiss

    var event: ScheduledEvent

    @State private var lectureID: UUID?
    @State private var showingConsent = false
    @State private var noteText = ""
    @State private var error: String?

    private var existingLecture: Lecture? {
        store.snapshot.lectures.first { $0.eventID == event.id }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                if recorder.isRecording {
                    recordingCard
                } else if let lecture = existingLecture {
                    processedCard(lecture)
                } else {
                    startCard
                }

                liveNotes

                if let error {
                    Text(error).font(.caption).foregroundStyle(.red).card()
                }
            }
            .padding(16)
            .padding(.bottom, 40)
        }
        .background(Color.screenBackground)
        .navigationTitle(event.title)
        .navigationBarTitleDisplayMode(.inline)
        .alert("Recording this class", isPresented: $showingConsent) {
            Button("Cancel", role: .cancel) { }
            Button("Start recording") { Task { await start() } }
        } message: {
            Text("""
            Audio is encrypted on this device and, with your current setting, \(store.snapshot.preferences.audioRetention.title.lowercased()).
            Check your institution's policy and your lecturer's permission before recording.
            """)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Format.range(event.window, calendar: store.clock.calendar))
                .font(.subheadline).foregroundStyle(.secondary)
            if let course = store.snapshot.course(event.courseID) {
                Text(course.displayName).font(.subheadline).foregroundStyle(Theme.Palette.course(course.colorHex))
            }
            if let location = event.constraints.location {
                Label(location.name, systemImage: "mappin.and.ellipse").font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private var startCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Capture this class")
                .font(.headline)
            Text("Record it once, and it becomes a transcript, structured notes, concepts in your knowledge map, and a revision schedule — automatically.")
                .font(.subheadline).foregroundStyle(.secondary)
            Button {
                showingConsent = true
            } label: {
                Label("Start recording", systemImage: "record.circle").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
        .card()
    }

    private var recordingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Circle().fill(.red).frame(width: 10, height: 10)
                    .opacity(recorder.state == .recording ? 1 : 0.4)
                Text(recorder.state == .paused ? "Paused" : "Recording")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(durationString)
                    .font(.title3.monospacedDigit())
            }

            GeometryReader { geometry in
                HStack(alignment: .center, spacing: 2) {
                    ForEach(0..<28, id: \.self) { index in
                        Capsule()
                            .fill(Color.accentColor.opacity(0.7))
                            .frame(
                                width: max(2, geometry.size.width / 40),
                                height: max(3, CGFloat(recorder.level) * 40 * (index % 3 == 0 ? 1 : 0.6))
                            )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: 44)

            HStack {
                Button {
                    recorder.mark()
                } label: {
                    Label("Mark this", systemImage: "flag").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    recorder.state == .paused ? recorder.resume() : recorder.pause()
                } label: {
                    Label(recorder.state == .paused ? "Resume" : "Pause", systemImage: recorder.state == .paused ? "play.fill" : "pause.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    Task { await finish() }
                } label: {
                    Label("Stop", systemImage: "stop.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }

            if !recorder.markers.isEmpty {
                Text("\(recorder.markers.count) moment\(recorder.markers.count == 1 ? "" : "s") marked")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func processedCard(_ lecture: Lecture) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(stateLabel(lecture)).font(.headline)
                Spacer()
                if lecture.processingState != .ready && lecture.processingState != .failed {
                    ProgressView()
                }
            }
            if pipeline.stage != .idle && pipeline.stage != .done {
                Text(pipeline.stage.label).font(.caption).foregroundStyle(.secondary)
            }
            if lecture.isReady {
                NavigationLink {
                    LectureDetailView(lectureID: lecture.id)
                } label: {
                    Label("Open the notes", systemImage: "doc.text").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            if lecture.processingState == .failed {
                Text(lecture.processingError ?? "Processing failed.").font(.caption).foregroundStyle(.red)
                Button("Try again") {
                    Task { await pipeline.reanalyse(lectureID: lecture.id) }
                }
            }
        }
        .card()
    }

    private var liveNotes: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Your own notes")
            TextField("Type anything the recording won't catch", text: $noteText, axis: .vertical)
                .lineLimit(3...10)
                .textFieldStyle(.roundedBorder)
            Button("Save note") { saveNote() }
                .disabled(noteText.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .card()
    }

    private var durationString: String {
        let total = Int(recorder.elapsed)
        return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }

    private func stateLabel(_ lecture: Lecture) -> String {
        switch lecture.processingState {
        case .idle: return "Saved"
        case .recording: return "Recording"
        case .transcribing: return "Transcribing"
        case .analysing: return "Analysing"
        case .ready: return "Notes ready"
        case .failed: return "Processing failed"
        }
    }

    // MARK: - Actions

    private func start() async {
        do {
            try await recorder.start()
            let lecture = Lecture(
                courseID: event.courseID,
                eventID: event.id,
                title: event.title,
                date: store.now,
                processingState: .recording
            )
            lectureID = lecture.id
            store.mutate { $0.lectures.append(lecture) }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func finish() async {
        guard let result = recorder.stop() else { return }
        guard let id = lectureID ?? existingLecture?.id else { return }
        await pipeline.process(
            lectureID: id,
            audioURL: result.url,
            duration: result.duration,
            markers: result.markers
        )
    }

    private func saveNote() {
        let text = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let id = lectureID ?? existingLecture?.id
        store.mutate { snapshot in
            if let id, let index = snapshot.lectures.firstIndex(where: { $0.id == id }) {
                var notes = snapshot.lectures[index].notes ?? LectureNotes()
                notes.userNotes += (notes.userNotes.isEmpty ? "" : "\n") + text
                snapshot.lectures[index].notes = notes
            } else {
                var lecture = Lecture(
                    courseID: event.courseID,
                    eventID: event.id,
                    title: event.title,
                    date: store.now,
                    processingState: .ready
                )
                var notes = LectureNotes()
                notes.userNotes = text
                lecture.notes = notes
                snapshot.lectures.append(lecture)
            }
        }
        noteText = ""
    }
}
