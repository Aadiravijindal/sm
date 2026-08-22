import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selection: Tab = .home
    @State private var showingRecovery = false
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable {
        case recovery, settings
        var id: String { rawValue }
    }

    enum Tab: Hashable {
        case home, plan, university, learn, assistant
    }

    var body: some View {
        Group {
            if !store.isLoaded {
                LoadingView()
            } else if !store.snapshot.preferences.profile.onboardingCompleted {
                OnboardingView()
            } else {
                main
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.isLoaded)
    }

    private var main: some View {
        TabView(selection: $selection) {
            NavigationStack {
                NowView(showingRecovery: $showingRecovery)
                    .toolbar { settingsButton }
            }
            .tabItem { Label("Now", systemImage: "sun.max") }
            .tag(Tab.home)

            NavigationStack {
                PlanView()
                    .toolbar { settingsButton }
            }
            .tabItem { Label("Plan", systemImage: "calendar") }
            .tag(Tab.plan)

            NavigationStack {
                UniversityView()
                    .toolbar { settingsButton }
            }
            .tabItem { Label("University", systemImage: "building.columns") }
            .tag(Tab.university)

            NavigationStack {
                LearnView()
                    .toolbar { settingsButton }
            }
            .tabItem { Label("Learn", systemImage: "brain.head.profile") }
            .tag(Tab.learn)

            NavigationStack {
                AssistantView()
                    .toolbar { settingsButton }
            }
            .tabItem { Label("Assistant", systemImage: "bubble.left.and.text.bubble.right") }
            .tag(Tab.assistant)
        }
        .sheet(item: $sheet) { destination in
            switch destination {
            case .recovery: RecoverySheet()
            case .settings: SettingsView()
            }
        }
        .onChange(of: showingRecovery) { _, isShowing in
            if isShowing { sheet = .recovery; showingRecovery = false }
        }
    }

    private var settingsButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                sheet = .settings
            } label: {
                Image(systemName: "gearshape")
            }
            .accessibilityLabel("Settings")
        }
    }
}

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Rebuilding your day…")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.screenBackground)
    }
}
