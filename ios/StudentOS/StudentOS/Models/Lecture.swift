import Foundation

/// A captured class: audio, transcript, and everything derived from it.
struct Lecture: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var courseID: UUID?
    /// The calendar occurrence this recording belongs to.
    var eventID: UUID?
    var title: String
    var date: Date
    var durationSeconds: Double = 0
    var weekNumber: Int?
    var lectureNumber: Int?

    /// Relative path inside the app's protected audio directory. Nil once the
    /// user's retention policy has deleted the raw audio.
    var audioFilename: String?
    var audioDeletedAt: Date?

    var transcript: Transcript?
    var notes: LectureNotes?
    var attachments: [LectureAttachment] = []
    var processingState: ProcessingState = .idle
    var processingError: String?
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    enum ProcessingState: String, Codable, Hashable {
        case idle
        case recording
        case transcribing
        case analysing
        case ready
        case failed
    }

    var hasAudio: Bool { audioFilename != nil && audioDeletedAt == nil }
    var isReady: Bool { processingState == .ready }
}

struct Transcript: Codable, Hashable {
    struct Segment: Codable, Hashable, Identifiable {
        var id: UUID = UUID()
        var start: Double
        var end: Double
        var text: String
        /// Best-effort speaker label ("Professor", "Student", "Me").
        var speaker: String?
        var confidence: Double = 1
    }

    var segments: [Segment] = []
    var language: String = "en"
    var producedBy: String = "on-device"
    var createdAt: Date = Date()

    var fullText: String { segments.map(\.text).joined(separator: " ") }

    func segment(at time: Double) -> Segment? {
        segments.first { time >= $0.start && time < $0.end }
    }

    func search(_ query: String) -> [Segment] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return segments.filter { $0.text.lowercased().contains(q) }
    }
}

/// Structured lecture intelligence — the thing that makes this more than a
/// transcription app.
struct LectureNotes: Codable, Hashable {
    struct KeyPoint: Codable, Hashable, Identifiable {
        var id: UUID = UUID()
        var text: String
        var timestamp: Double?
        var conceptName: String?
    }

    struct Emphasis: Codable, Hashable, Identifiable {
        var id: UUID = UUID()
        /// What the professor actually said, quoted.
        var quote: String
        var timestamp: Double?
        /// Why we think it matters ("said 'this will be on the exam'").
        var reason: String
    }

    struct OpenQuestion: Codable, Hashable, Identifiable {
        var id: UUID = UUID()
        var question: String
        var answered: Bool = false
        var answer: String?
    }

    var summary: String = ""
    var outline: [String] = []
    var keyPoints: [KeyPoint] = []
    var definitions: [String: String] = [:]
    var professorEmphasis: [Emphasis] = []
    var openQuestions: [OpenQuestion] = []
    var actionItems: [String] = []
    var conceptNames: [String] = []
    var suggestedRevisionMinutes: Int = 20
    var userNotes: String = ""
    var generatedBy: String = ""
    var generatedAt: Date = Date()
}

struct LectureAttachment: Codable, Hashable, Identifiable {
    enum Kind: String, Codable, Hashable { case photo, slide, pdf, link, text }
    var id: UUID = UUID()
    var kind: Kind
    var filename: String?
    var url: String?
    var caption: String = ""
    var capturedAt: Date = Date()
    /// Seconds into the recording, when captured live.
    var timestamp: Double?
    /// OCR / extracted text, so slides are searchable alongside the transcript.
    var extractedText: String = ""
}
