import Foundation
import Combine
import os

/// Turns a finished recording into notes, concepts and a revision schedule.
///
/// `Schedule → Class → Recording → Transcript → Notes → Knowledge → Revision`
/// is the whole second half of the product, and this is the function that walks
/// it, step by step, with the user's privacy settings deciding how far the data
/// is allowed to travel.
@MainActor
final class LecturePipeline: ObservableObject {
    enum Stage: Equatable {
        case idle
        case saving
        case transcribing(Double)
        case analysing
        case building
        case done
        case failed(String)

        var label: String {
            switch self {
            case .idle: return ""
            case .saving: return "Securing the recording…"
            case .transcribing(let p): return "Transcribing… \(Int(p * 100))%"
            case .analysing: return "Working out what mattered…"
            case .building: return "Updating your knowledge map…"
            case .done: return "Ready"
            case .failed(let m): return m
            }
        }
    }

    @Published private(set) var stage: Stage = .idle

    private let store: AppStore
    private let transcriber = SpeechTranscriber()
    private let logger = Logger(subsystem: "com.studentos.app", category: "LecturePipeline")
    private let aiFactory: @MainActor () -> AIProvider?

    init(store: AppStore, aiFactory: @escaping @MainActor () -> AIProvider?) {
        self.store = store
        self.aiFactory = aiFactory
    }

    /// Full path: raw audio in, everything else out.
    func process(
        lectureID: UUID,
        audioURL: URL,
        duration: TimeInterval,
        markers: [Double]
    ) async {
        let clock = store.clock
        let now = store.now

        // 1. Secure the audio first. If anything later fails, the recording is
        //    still safe and can be reprocessed.
        stage = .saving
        let filename = "lecture-\(lectureID.uuidString).m4a"
        var playbackURL = audioURL
        do {
            let data = try Data(contentsOf: audioURL)
            try store.media.write(data, filename: filename)
            playbackURL = try store.media.decryptedCopyForPlayback(filename)
            try? FileManager.default.removeItem(at: audioURL)
        } catch {
            stage = .failed("Could not save the recording: \(error.localizedDescription)")
            return
        }

        store.mutate { snapshot in
            guard let index = snapshot.lectures.firstIndex(where: { $0.id == lectureID }) else { return }
            snapshot.lectures[index].audioFilename = filename
            snapshot.lectures[index].durationSeconds = duration
            snapshot.lectures[index].processingState = .transcribing
        }

        // 2. Transcribe, on-device unless the user has opted into the cloud.
        stage = .transcribing(0)
        let onDeviceOnly = store.snapshot.preferences.ai.processingLocation == .onDeviceOnly
            || !store.snapshot.preferences.ai.shareTranscriptsWithCloud
        let transcript: Transcript
        do {
            transcript = try await transcriber.transcribe(
                url: playbackURL,
                onDeviceOnly: onDeviceOnly,
                progress: { [weak self] progress in
                    Task { @MainActor in self?.stage = .transcribing(progress) }
                }
            )
        } catch {
            store.mutate { snapshot in
                guard let index = snapshot.lectures.firstIndex(where: { $0.id == lectureID }) else { return }
                snapshot.lectures[index].processingState = .failed
                snapshot.lectures[index].processingError = error.localizedDescription
            }
            stage = .failed(error.localizedDescription)
            return
        }

        store.mutate { snapshot in
            guard let index = snapshot.lectures.firstIndex(where: { $0.id == lectureID }) else { return }
            snapshot.lectures[index].transcript = transcript
            snapshot.lectures[index].processingState = .analysing
        }

        // 3. Analyse. Cloud when permitted, on-device otherwise — and the
        //    on-device path is a real fallback, not a stub.
        stage = .analysing
        var notes = LocalLectureAnalyser().analyse(
            transcript: transcript,
            courseTitle: store.snapshot.course(store.snapshot.lecture(lectureID)?.courseID)?.title,
            attachments: store.snapshot.lecture(lectureID)?.attachments ?? []
        )

        if store.snapshot.preferences.ai.shareTranscriptsWithCloud,
           store.snapshot.preferences.ai.processingLocation != .onDeviceOnly,
           let provider = aiFactory(), provider.isAvailable {
            if let enriched = await enrich(notes: notes, transcript: transcript, lectureID: lectureID, provider: provider) {
                notes = enriched
            }
        }

        // Markers the user dropped during class are strong signals.
        for marker in markers {
            if let segment = transcript.segment(at: marker) {
                notes.keyPoints.insert(
                    LectureNotes.KeyPoint(text: segment.text, timestamp: segment.start, conceptName: nil),
                    at: 0
                )
                notes.professorEmphasis.append(LectureNotes.Emphasis(
                    quote: segment.text,
                    timestamp: segment.start,
                    reason: "You marked this during the lecture"
                ))
            }
        }

        // 4. Fold into the knowledge graph and schedule revision.
        stage = .building
        store.mutate { snapshot in
            guard let index = snapshot.lectures.firstIndex(where: { $0.id == lectureID }) else { return }
            snapshot.lectures[index].notes = notes
            snapshot.lectures[index].processingState = .ready
            snapshot.lectures[index].updatedAt = now

            let lecture = snapshot.lectures[index]
            snapshot.knowledge = KnowledgeGraphBuilder(clock: clock).integrate(
                lecture: lecture,
                into: snapshot.knowledge,
                allLectures: snapshot.lectures,
                now: now
            )

            if snapshot.preferences.study.autoScheduleRevision {
                let reviews = RevisionScheduler(clock: clock).scheduleReviews(
                    for: lecture,
                    graph: snapshot.knowledge,
                    existing: snapshot.reviewItems,
                    exams: snapshot.exams,
                    now: now
                )
                snapshot.reviewItems.append(contentsOf: reviews)
            }
        }

        store.applyRetentionPolicy()
        store.replan(reason: "lecture processed")
        stage = .done
    }

    /// Re-runs analysis on an existing transcript, e.g. after the user enables
    /// cloud processing or edits the course the lecture belongs to.
    func reanalyse(lectureID: UUID) async {
        guard let lecture = store.snapshot.lecture(lectureID), let transcript = lecture.transcript else { return }
        stage = .analysing
        var notes = LocalLectureAnalyser().analyse(
            transcript: transcript,
            courseTitle: store.snapshot.course(lecture.courseID)?.title,
            attachments: lecture.attachments
        )
        if store.snapshot.preferences.ai.shareTranscriptsWithCloud,
           let provider = aiFactory(), provider.isAvailable,
           let enriched = await enrich(notes: notes, transcript: transcript, lectureID: lectureID, provider: provider) {
            notes = enriched
        }
        store.mutate { snapshot in
            guard let index = snapshot.lectures.firstIndex(where: { $0.id == lectureID }) else { return }
            snapshot.lectures[index].notes = notes
            snapshot.lectures[index].processingState = .ready
        }
        stage = .done
    }

    // MARK: - Cloud enrichment

    private func enrich(
        notes: LectureNotes,
        transcript: Transcript,
        lectureID: UUID,
        provider: AIProvider
    ) async -> LectureNotes? {
        let lecture = store.snapshot.lecture(lectureID)
        let course = store.snapshot.course(lecture?.courseID)
        // Cap what we send. A three-hour lecture does not need to travel whole.
        let text = String(transcript.fullText.prefix(48_000))

        let request = AIRequest(
            system: Prompts.lectureAnalysis(courseTitle: course?.title, lectureTitle: lecture?.title),
            messages: [AIMessage(role: .user, text: text)],
            tools: [],
            maxTokens: 4000,
            temperature: 0.2,
            model: store.snapshot.preferences.ai.heavyModel
        )

        do {
            let response = try await provider.complete(request)
            guard let json = Self.extractJSON(from: response.text) else { return nil }
            return merge(local: notes, cloud: json, transcript: transcript)
        } catch {
            logger.error("Cloud enrichment failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Cloud output is merged into, never allowed to silently replace, the local
    /// analysis — so a bad model response degrades quality rather than losing
    /// the user's notes.
    private func merge(local: LectureNotes, cloud: JSONValue, transcript: Transcript) -> LectureNotes {
        var notes = local
        notes.generatedBy = "cloud+on-device"

        if let summary = cloud["summary"]?.stringValue, !summary.isEmpty { notes.summary = summary }
        if let outline = cloud["outline"]?.arrayValue {
            let items = outline.compactMap(\.stringValue)
            if !items.isEmpty { notes.outline = items }
        }
        if let concepts = cloud["concepts"]?.arrayValue {
            notes.conceptNames = (concepts.compactMap(\.stringValue) + notes.conceptNames).uniqued()
        }
        if let definitions = cloud["definitions"]?.objectValue {
            for (key, value) in definitions {
                if let text = value.stringValue { notes.definitions[key] = text }
            }
        }
        if let points = cloud["keyPoints"]?.arrayValue {
            let mapped = points.compactMap { point -> LectureNotes.KeyPoint? in
                guard let text = point["text"]?.stringValue ?? point.stringValue else { return nil }
                return LectureNotes.KeyPoint(
                    text: text,
                    timestamp: point["timestamp"]?.doubleValue,
                    conceptName: point["concept"]?.stringValue
                )
            }
            if !mapped.isEmpty { notes.keyPoints = mapped }
        }
        if let emphasis = cloud["emphasis"]?.arrayValue {
            let mapped = emphasis.compactMap { item -> LectureNotes.Emphasis? in
                guard let quote = item["quote"]?.stringValue else { return nil }
                // Only trust a quote that actually appears in the transcript.
                guard transcript.fullText.localizedCaseInsensitiveContains(quote.prefix(30)) else { return nil }
                return LectureNotes.Emphasis(
                    quote: quote,
                    timestamp: item["timestamp"]?.doubleValue,
                    reason: item["reason"]?.stringValue ?? "The professor stressed this"
                )
            }
            notes.professorEmphasis = (mapped + notes.professorEmphasis).uniqued()
        }
        if let questions = cloud["questions"]?.arrayValue {
            let mapped = questions.compactMap(\.stringValue).map { LectureNotes.OpenQuestion(question: $0) }
            if !mapped.isEmpty { notes.openQuestions = mapped }
        }
        if let actions = cloud["actionItems"]?.arrayValue {
            notes.actionItems = (actions.compactMap(\.stringValue) + notes.actionItems).uniqued()
        }
        if let minutes = cloud["suggestedRevisionMinutes"]?.intValue {
            notes.suggestedRevisionMinutes = min(60, max(5, minutes))
        }
        return notes
    }

    static func extractJSON(from text: String) -> JSONValue? {
        if let data = text.data(using: .utf8), let value = JSONValue.from(data) { return value }
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end else { return nil }
        let slice = String(text[start...end])
        guard let data = slice.data(using: .utf8) else { return nil }
        return JSONValue.from(data)
    }
}
