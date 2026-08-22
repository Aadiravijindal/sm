import Foundation
import AVFoundation
import Combine
import os

/// Records a class.
///
/// Deliberately explicit: recording never starts on its own, the indicator is
/// always visible while it runs, and the file is encrypted the moment it stops.
@MainActor
final class AudioRecorder: NSObject, ObservableObject {
    enum State: Equatable {
        case idle
        case preparing
        case recording
        case paused
        case finishing
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var level: Float = 0
    @Published private(set) var markers: [Double] = []

    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var workingURL: URL?
    private let logger = Logger(subsystem: "com.studentos.app", category: "AudioRecorder")

    var isRecording: Bool { state == .recording || state == .paused }

    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            if #available(iOS 17.0, *) {
                AVAudioApplication.requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            } else {
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        }
    }

    func start() async throws {
        guard !isRecording else { return }
        state = .preparing
        guard await requestPermission() else {
            state = .failed("Microphone access is off. Turn it on in Settings if you want to record classes.")
            throw RecordingError.permissionDenied
        }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.allowBluetooth, .defaultToSpeaker])
        try session.setActive(true, options: [])

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("lecture-\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 22_050.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 32_000,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
        ]

        let recorder = try AVAudioRecorder(url: url, settings: settings)
        recorder.isMeteringEnabled = true
        recorder.delegate = self
        guard recorder.record() else {
            state = .failed("Could not start recording.")
            throw RecordingError.couldNotStart
        }

        self.recorder = recorder
        self.workingURL = url
        self.elapsed = 0
        self.markers = []
        self.state = .recording
        startTimer()
    }

    func pause() {
        guard state == .recording else { return }
        recorder?.pause()
        state = .paused
    }

    func resume() {
        guard state == .paused else { return }
        recorder?.record()
        state = .recording
    }

    /// Drops a marker at the current position — "this bit matters".
    func mark() {
        guard isRecording else { return }
        markers.append(elapsed)
    }

    /// Stops and returns the temporary file plus its duration.
    func stop() -> (url: URL, duration: TimeInterval, markers: [Double])? {
        guard let recorder, let url = workingURL else { return nil }
        state = .finishing
        let duration = recorder.currentTime
        recorder.stop()
        stopTimer()
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        self.recorder = nil
        self.workingURL = nil
        state = .idle
        return (url, duration > 0 ? duration : elapsed, markers)
    }

    func cancel() {
        recorder?.stop()
        stopTimer()
        if let workingURL { try? FileManager.default.removeItem(at: workingURL) }
        recorder = nil
        workingURL = nil
        state = .idle
        elapsed = 0
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let recorder = self.recorder else { return }
                recorder.updateMeters()
                self.elapsed = recorder.currentTime
                let power = recorder.averagePower(forChannel: 0)
                self.level = max(0, min(1, (power + 55) / 55))
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    enum RecordingError: Error, LocalizedError {
        case permissionDenied
        case couldNotStart

        var errorDescription: String? {
            switch self {
            case .permissionDenied: return "Microphone access is required to record a class."
            case .couldNotStart: return "Recording could not start."
            }
        }
    }
}

extension AudioRecorder: AVAudioRecorderDelegate {
    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        Task { @MainActor in
            self.state = .failed(error?.localizedDescription ?? "Recording failed.")
        }
    }
}
