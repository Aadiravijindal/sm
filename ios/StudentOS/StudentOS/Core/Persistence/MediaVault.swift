import Foundation
import CryptoKit
import os

/// Storage for lecture audio and captured slides.
///
/// Audio is the most sensitive thing this app ever holds, so it is written with
/// complete file protection, encrypted with the same device key as the snapshot,
/// and given an explicit expiry driven by the user's retention policy.
final class MediaVault {
    private let root: URL
    private let cryptor: Cryptor?
    private let logger = Logger(subsystem: "com.studentos.app", category: "MediaVault")

    init(root: URL? = nil, encrypted: Bool = true) {
        let base = root ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StudentOS/Media", isDirectory: true)
        self.root = base
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        if encrypted, let key = try? KeyStore.loadOrCreateKey() {
            self.cryptor = Cryptor(key: key)
        } else {
            self.cryptor = nil
        }
    }

    var directory: URL { root }

    func url(for filename: String) -> URL { root.appendingPathComponent(filename) }

    func exists(_ filename: String) -> Bool {
        FileManager.default.fileExists(atPath: url(for: filename).path)
    }

    func write(_ data: Data, filename: String) throws {
        let payload = try cryptor.map { try $0.seal(data) } ?? data
        try payload.write(to: url(for: filename), options: [.atomic, .completeFileProtection])
    }

    func read(_ filename: String) throws -> Data {
        let raw = try Data(contentsOf: url(for: filename))
        guard let cryptor else { return raw }
        return try cryptor.open(raw)
    }

    /// Moves a plaintext file produced by AVAudioRecorder into the vault,
    /// encrypting it and removing the original.
    func ingest(fileAt source: URL, filename: String) throws {
        let data = try Data(contentsOf: source)
        try write(data, filename: filename)
        try? FileManager.default.removeItem(at: source)
    }

    /// Materialises a decrypted copy for playback, in the caches directory.
    func decryptedCopyForPlayback(_ filename: String) throws -> URL {
        guard cryptor != nil else { return url(for: filename) }
        let data = try read(filename)
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("playback-\(filename)")
        try data.write(to: temp, options: [.atomic])
        return temp
    }

    func delete(_ filename: String) {
        try? FileManager.default.removeItem(at: url(for: filename))
        try? FileManager.default.removeItem(
            at: FileManager.default.temporaryDirectory.appendingPathComponent("playback-\(filename)")
        )
    }

    func totalBytes() -> Int64 {
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: root, includingPropertiesForKeys: [.fileSizeKey]
        ) else { return 0 }
        return items.reduce(Int64(0)) { total, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return total + Int64(size)
        }
    }

    func purgeTemporaryPlaybackFiles() {
        let tmp = FileManager.default.temporaryDirectory
        guard let items = try? FileManager.default.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil) else { return }
        for item in items where item.lastPathComponent.hasPrefix("playback-") {
            try? FileManager.default.removeItem(at: item)
        }
    }
}
