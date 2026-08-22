import SwiftUI
import UniformTypeIdentifiers

struct AISettings: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var assistant: AssistantService
    @State private var apiKey = ""
    @State private var keySaved = false

    var body: some View {
        Form {
            SwiftUI.Section {
                Picker("Processing", selection: Binding(
                    get: { store.snapshot.preferences.ai.processingLocation },
                    set: { value in store.mutate { $0.preferences.ai.processingLocation = value } }
                )) {
                    ForEach(ProcessingLocation.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Text(store.snapshot.preferences.ai.processingLocation.explanation)
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("Where your data is processed")
            }

            SwiftUI.Section {
                Toggle("Send schedule context", isOn: Binding(
                    get: { store.snapshot.preferences.ai.shareScheduleWithCloud },
                    set: { value in store.mutate { $0.preferences.ai.shareScheduleWithCloud = value } }
                ))
                Toggle("Send lecture transcripts", isOn: Binding(
                    get: { store.snapshot.preferences.ai.shareTranscriptsWithCloud },
                    set: { value in store.mutate { $0.preferences.ai.shareTranscriptsWithCloud = value } }
                ))
            } header: {
                Text("What may leave the device")
            } footer: {
                Text("Audio recordings are never uploaded. Transcripts are only sent when this is on, and only for the lecture you're working with.")
            }

            SwiftUI.Section {
                SecureField("API key", text: $apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(keySaved ? "Saved" : "Save key") {
                    KeyStore.setSecret(apiKey.trimmingCharacters(in: .whitespacesAndNewlines), for: "anthropic")
                    apiKey = ""
                    keySaved = true
                }
                if KeyStore.secret(for: "anthropic") != nil {
                    Button(role: .destructive) {
                        KeyStore.setSecret(nil, for: "anthropic")
                        keySaved = false
                    } label: { Text("Remove key") }
                }
            } header: {
                Text("Cloud provider")
            } footer: {
                Text("Stored in the iOS Keychain on this device only. Without a key, StudentOS uses its on-device planner and analyser — everything still works.")
            }

            SwiftUI.Section("Models") {
                TextField("Conversation model", text: Binding(
                    get: { store.snapshot.preferences.ai.model },
                    set: { value in store.mutate { $0.preferences.ai.model = value } }
                ))
                TextField("Lecture analysis model", text: Binding(
                    get: { store.snapshot.preferences.ai.heavyModel },
                    set: { value in store.mutate { $0.preferences.ai.heavyModel = value } }
                ))
            }

            SwiftUI.Section("Behaviour") {
                Toggle("Let the assistant push back", isOn: Binding(
                    get: { store.snapshot.preferences.ai.allowsPushback },
                    set: { value in store.mutate { $0.preferences.ai.allowsPushback = value } }
                ))
                Picker("Verbosity", selection: Binding(
                    get: { store.snapshot.preferences.ai.verbosity },
                    set: { value in store.mutate { $0.preferences.ai.verbosity = value } }
                )) {
                    ForEach(AIPreferences.Verbosity.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Text("With pushback on, the assistant will tell you when a request is a bad idea — and then do it anyway if you insist.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("AI")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PrivacySettings: View {
    @EnvironmentObject private var store: AppStore
    @State private var exporting = false
    @State private var importing = false
    @State private var confirmErase = false
    @State private var exportURL: URL?
    @State private var message: String?

    var body: some View {
        Form {
            SwiftUI.Section {
                Toggle("Encrypt everything on this device", isOn: Binding(
                    get: { store.snapshot.preferences.encryptLocalData },
                    set: { value in Task { await store.setEncryption(value) } }
                ))
            } footer: {
                Text("AES-GCM with a key held in the Secure Enclave-backed Keychain, available only after this device is unlocked. Applies to your schedule, notes and lecture audio.")
            }

            SwiftUI.Section {
                Picker("Keep lecture audio", selection: Binding(
                    get: { store.snapshot.preferences.audioRetention },
                    set: { value in
                        store.mutate { $0.preferences.audioRetention = value }
                        store.applyRetentionPolicy()
                    }
                )) {
                    ForEach(AudioRetentionPolicy.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                LabeledContent("Audio stored", value: store.storageSummary())
                Button("Delete all lecture audio now", role: .destructive) { deleteAllAudio() }
            } header: {
                Text("Recordings")
            } footer: {
                Text("Transcripts and notes are kept when audio is deleted, so your revision material survives.")
            }

            SwiftUI.Section {
                Button("Export everything") { Task { await export() } }
                Button("Import a backup") { importing = true }
            } header: {
                Text("Your data is yours")
            } footer: {
                Text("Export produces a readable JSON file containing everything StudentOS holds about you.")
            }

            SwiftUI.Section {
                Button("Delete everything", role: .destructive) { confirmErase = true }
            } footer: {
                Text("Irreversible. Removes your schedule, courses, notes, recordings, learned patterns and the encryption key itself.")
            }

            if let message {
                SwiftUI.Section { Text(message).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Delete everything?", isPresented: $confirmErase) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) { Task { await store.eraseEverything() } }
        } message: {
            Text("This cannot be undone.")
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { outcome in
            guard case .success(let url) = outcome else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                message = "Could not read that file."
                return
            }
            Task {
                let ok = await store.importData(data)
                message = ok ? "Imported." : "That file wasn't a StudentOS export."
            }
        }
        .sheet(isPresented: $exporting) {
            if let exportURL {
                ShareLink(item: exportURL) { Text("Share the export") }
                    .padding()
                    .presentationDetents([.height(160)])
            }
        }
    }

    private func export() async {
        guard let data = await store.exportData() else {
            message = "Export failed."
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("studentos-export.json")
        do {
            try data.write(to: url, options: [.atomic])
            exportURL = url
            exporting = true
        } catch {
            message = error.localizedDescription
        }
    }

    private func deleteAllAudio() {
        for lecture in store.snapshot.lectures {
            if let filename = lecture.audioFilename { store.media.delete(filename) }
        }
        store.mutate { snapshot in
            for index in snapshot.lectures.indices where snapshot.lectures[index].audioFilename != nil {
                snapshot.lectures[index].audioFilename = nil
                snapshot.lectures[index].audioDeletedAt = Date()
            }
        }
        message = "All lecture audio deleted. Transcripts and notes kept."
    }
}
