import Foundation
import Speech
import AVFoundation
import os

/// On-device transcription with `SFSpeechRecognizer`.
///
/// Runs entirely locally when the device supports it, which keeps lecture audio
/// — the most sensitive data the app holds — off the network by default.
struct SpeechTranscriber {
    let logger = Logger(subsystem: "com.studentos.app", category: "Transcriber")

    enum TranscriptionError: Error, LocalizedError {
        case notAuthorised
        case unavailable
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .notAuthorised: return "Speech recognition permission was declined."
            case .unavailable: return "Speech recognition isn't available for this language on this device."
            case .failed(let m): return m
            }
        }
    }

    static func requestAuthorisation() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    /// Transcribes a finished recording. `onDeviceOnly` forces Apple's local
    /// recogniser and fails rather than silently falling back to their servers.
    func transcribe(
        url: URL,
        locale: Locale = .current,
        onDeviceOnly: Bool,
        progress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> Transcript {
        guard await Self.requestAuthorisation() else { throw TranscriptionError.notAuthorised }
        guard let recogniser = SFSpeechRecognizer(locale: locale), recogniser.isAvailable else {
            throw TranscriptionError.unavailable
        }
        if onDeviceOnly && !recogniser.supportsOnDeviceRecognition {
            throw TranscriptionError.unavailable
        }

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = false
        request.requiresOnDeviceRecognition = onDeviceOnly
        request.taskHint = .dictation
        if #available(iOS 16.0, *) { request.addsPunctuation = true }

        let duration = try await assetDuration(url: url)

        return try await withCheckedThrowingContinuation { continuation in
            var finished = false
            recogniser.recognitionTask(with: request) { result, error in
                if let error {
                    guard !finished else { return }
                    finished = true
                    continuation.resume(throwing: TranscriptionError.failed(error.localizedDescription))
                    return
                }
                guard let result else { return }
                if let progress, duration > 0, let last = result.bestTranscription.segments.last {
                    progress(min(1, (last.timestamp + last.duration) / duration))
                }
                guard result.isFinal, !finished else { return }
                finished = true
                let segments = Self.group(result.bestTranscription.segments)
                continuation.resume(returning: Transcript(
                    segments: segments,
                    language: locale.identifier,
                    producedBy: onDeviceOnly ? "on-device" : "apple-speech"
                ))
            }
        }
    }

    private func assetDuration(url: URL) async throws -> Double {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        return CMTimeGetSeconds(duration)
    }

    /// Word-level segments are useless to a human. Group them into sentences of
    /// roughly 20 seconds so the transcript is navigable.
    private static func group(_ segments: [SFTranscriptionSegment], targetSeconds: Double = 20) -> [Transcript.Segment] {
        var out: [Transcript.Segment] = []
        var buffer: [SFTranscriptionSegment] = []

        func flush() {
            guard let first = buffer.first, let last = buffer.last else { return }
            let text = buffer.map(\.substring).joined(separator: " ")
            let confidence = buffer.map { Double($0.confidence) }.reduce(0, +) / Double(buffer.count)
            out.append(Transcript.Segment(
                start: first.timestamp,
                end: last.timestamp + last.duration,
                text: text,
                confidence: confidence
            ))
            buffer = []
        }

        for segment in segments {
            buffer.append(segment)
            guard let first = buffer.first else { continue }
            let span = segment.timestamp + segment.duration - first.timestamp
            let endsSentence = segment.substring.hasSuffix(".") || segment.substring.hasSuffix("?") || segment.substring.hasSuffix("!")
            if span >= targetSeconds || (endsSentence && span >= targetSeconds / 2) { flush() }
        }
        flush()
        return out
    }
}
