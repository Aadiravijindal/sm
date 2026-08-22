import Foundation
import CryptoKit
import os

/// Durable storage for the whole app state.
///
/// Writes are atomic and debounced; the file is AES-GCM encrypted when the user
/// keeps the default privacy setting. A `.bak` copy of the last good snapshot is
/// retained so a corrupt write can never lose a semester of work.
actor SnapshotStore {
    enum StoreError: Error, LocalizedError {
        case decodeFailed(String)

        var errorDescription: String? {
            switch self {
            case .decodeFailed(let reason): return "Could not read your data: \(reason)"
            }
        }
    }

    private let directory: URL
    private let fileURL: URL
    private let backupURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private var cryptor: Cryptor?
    private let logger = Logger(subsystem: "com.studentos.app", category: "SnapshotStore")

    init(directory: URL? = nil, encrypted: Bool = true) {
        let base = directory ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StudentOS", isDirectory: true)
        self.directory = base
        self.fileURL = base.appendingPathComponent("snapshot.dat")
        self.backupURL = base.appendingPathComponent("snapshot.bak")

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        if encrypted, let key = try? KeyStore.loadOrCreateKey() {
            self.cryptor = Cryptor(key: key)
        }
    }

    var storageDirectory: URL { directory }

    func load() throws -> AppSnapshot {
        for url in [fileURL, backupURL] {
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            do {
                let raw = try Data(contentsOf: url)
                let plain = try decryptIfNeeded(raw)
                return try decoder.decode(AppSnapshot.self, from: plain)
            } catch {
                logger.error("Failed to load snapshot at \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
                continue
            }
        }
        return AppSnapshot()
    }

    func save(_ snapshot: AppSnapshot) throws {
        let plain = try encoder.encode(snapshot)
        let payload = try encryptIfNeeded(plain)
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try? FileManager.default.removeItem(at: backupURL)
            try? FileManager.default.copyItem(at: fileURL, to: backupURL)
        }
        try payload.write(to: fileURL, options: [.atomic, .completeFileUntilFirstUserAuthentication])
    }

    /// Plain JSON for the "export everything" privacy control.
    func exportJSON(_ snapshot: AppSnapshot) throws -> Data {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try enc.encode(snapshot)
    }

    func importJSON(_ data: Data) throws -> AppSnapshot {
        do {
            return try decoder.decode(AppSnapshot.self, from: data)
        } catch {
            throw StoreError.decodeFailed(error.localizedDescription)
        }
    }

    /// Irreversibly removes every byte the app has stored, key included.
    func eraseEverything() throws {
        try? FileManager.default.removeItem(at: fileURL)
        try? FileManager.default.removeItem(at: backupURL)
        let media = directory.appendingPathComponent("Media", isDirectory: true)
        try? FileManager.default.removeItem(at: media)
        KeyStore.deleteKey()
        cryptor = nil
    }

    func setEncryption(enabled: Bool, snapshot: AppSnapshot) throws {
        if enabled {
            cryptor = Cryptor(key: try KeyStore.loadOrCreateKey())
        } else {
            cryptor = nil
        }
        try save(snapshot)
    }

    private func encryptIfNeeded(_ data: Data) throws -> Data {
        guard let cryptor else { return Data([0x00]) + data }
        return Data([0x01]) + (try cryptor.seal(data))
    }

    private func decryptIfNeeded(_ data: Data) throws -> Data {
        guard let marker = data.first else { return data }
        let body = data.dropFirst()
        if marker == 0x00 { return Data(body) }
        guard let cryptor else {
            throw StoreError.decodeFailed("This data is encrypted but the key is unavailable.")
        }
        return try cryptor.open(Data(body))
    }
}
