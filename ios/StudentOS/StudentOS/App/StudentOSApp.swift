import SwiftUI

@main
struct StudentOSApp: App {
    @StateObject private var store: AppStore
    @StateObject private var assistant: AssistantService
    @StateObject private var quiz: QuizService
    @StateObject private var pipeline: LecturePipeline
    @StateObject private var recorder = AudioRecorder()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let store = AppStore()
        let assistant = AssistantService(store: store)
        _store = StateObject(wrappedValue: store)
        _assistant = StateObject(wrappedValue: assistant)
        _quiz = StateObject(wrappedValue: QuizService(store: store, providerFactory: { [weak assistant] in assistant?.cloudProvider }))
        _pipeline = StateObject(wrappedValue: LecturePipeline(store: store, aiFactory: { [weak assistant] in assistant?.cloudProvider }))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(assistant)
                .environmentObject(quiz)
                .environmentObject(pipeline)
                .environmentObject(recorder)
                .task { await store.load() }
                .tint(Theme.Palette.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                store.replan(reason: "foreground")
            case .background:
                Task { await store.saveNow() }
                store.media.purgeTemporaryPlaybackFiles()
            default:
                break
            }
        }
    }
}
