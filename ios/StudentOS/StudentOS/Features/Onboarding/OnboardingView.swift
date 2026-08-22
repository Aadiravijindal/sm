import SwiftUI

/// Four screens, no account, no upsell. The goal is a working schedule inside
/// two minutes.
struct OnboardingView: View {
    @EnvironmentObject private var store: AppStore
    @State private var page = 0

    @State private var name = ""
    @State private var institution = ""
    @State private var wakeTime = Date()
    @State private var bedTime = Date()
    @State private var sleepTarget: Double = 8
    @State private var peak: PeakTime = .morning
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable {
        case importTimetable, course
        var id: String { rawValue }
    }

    enum PeakTime: String, CaseIterable, Identifiable {
        case morning = "Mornings", afternoon = "Afternoons", evening = "Evenings", night = "Late night"
        var id: String { rawValue }

        var profile: EnergyProfile {
            var p = EnergyProfile.default
            switch self {
            case .morning: break
            case .afternoon:
                p.hourlyFocus = [0.05,0.05,0.05,0.05,0.05,0.08,0.25,0.4,0.55,0.65,0.7,0.72,
                                 0.6,0.75,0.88,0.9,0.85,0.7,0.6,0.6,0.55,0.45,0.3,0.12]
            case .evening:
                p.hourlyFocus = [0.05,0.05,0.05,0.05,0.05,0.08,0.2,0.35,0.5,0.58,0.6,0.55,
                                 0.45,0.5,0.6,0.65,0.72,0.8,0.86,0.9,0.86,0.72,0.5,0.2]
            case .night:
                p.hourlyFocus = [0.5,0.35,0.2,0.1,0.05,0.05,0.1,0.2,0.32,0.42,0.5,0.5,
                                 0.42,0.45,0.5,0.55,0.6,0.65,0.72,0.8,0.88,0.92,0.85,0.7]
            }
            return p
        }
    }

    var body: some View {
        TabView(selection: $page) {
            welcome.tag(0)
            about.tag(1)
            rhythm.tag(2)
            setup.tag(3)
        }
        .tabViewStyle(.page)
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        .background(Color.screenBackground)
        .sheet(item: $sheet) { destination in
            switch destination {
            case .importTimetable: TimetableImportView()
            case .course: CourseEditor(course: nil)
            }
        }
        .onAppear {
            wakeTime = store.clock.date(onDayOf: store.now, minutesSinceMidnight: 7 * 60 + 30)
            bedTime = store.clock.date(onDayOf: store.now, minutesSinceMidnight: 23 * 60 + 30)
        }
    }

    private var welcome: some View {
        page(
            title: "Your plan is going to fail.",
            body: """
            That's fine. It's what plans do.

            StudentOS assumes it. Sleep through a 9am, get dragged out at short notice, discover an assignment takes four hours instead of one — you don't repair the timetable. It rebuilds itself around what actually happened.
            """,
            action: "Alright"
        ) { page = 1 }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("A couple of things").font(.title.weight(.semibold))
            VStack(alignment: .leading, spacing: 12) {
                TextField("What should I call you?", text: $name)
                    .textFieldStyle(.roundedBorder)
                TextField("Where do you study?", text: $institution)
                    .textFieldStyle(.roundedBorder)
            }
            Text("Everything stays on this device unless you turn cloud processing on later.")
                .font(.caption).foregroundStyle(.secondary)
            Spacer()
            Button("Next") { page = 2 }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
        }
        .padding(28)
    }

    private var rhythm: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Your rhythm").font(.title.weight(.semibold))
            Text("A rough starting point. It corrects itself as you use the app.")
                .font(.subheadline).foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 14) {
                DatePicker("Usually up at", selection: $wakeTime, displayedComponents: [.hourAndMinute])
                DatePicker("Usually in bed by", selection: $bedTime, displayedComponents: [.hourAndMinute])
                VStack(alignment: .leading) {
                    Text("Sleep target: \(String(format: "%.1f", sleepTarget)) hours")
                    Slider(value: $sleepTarget, in: 5...10, step: 0.25)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("You focus best in the…").font(.subheadline)
                    Picker("Peak", selection: $peak) {
                        ForEach(PeakTime.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    EnergyCurveView(profile: peak.profile, highlightHour: nil)
                        .frame(height: 60)
                }
            }
            Spacer()
            Button("Next") { page = 3 }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
        }
        .padding(28)
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Your classes").font(.title.weight(.semibold))
            Text("Import your timetable and StudentOS knows what it can't move. You can skip this and add things later.")
                .font(.subheadline).foregroundStyle(.secondary)

            Button {
                save()
                sheet = .importTimetable
            } label: {
                Label("Import a timetable", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Button {
                save()
                sheet = .course
            } label: {
                Label("Add a course by hand", systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Spacer()

            Button {
                finish()
            } label: {
                Text("Start").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(28)
    }

    private func page(title: String, body text: String, action: String, onNext: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text(title).font(.largeTitle.weight(.semibold))
            Text(text).font(.body).foregroundStyle(.secondary)
            Spacer()
            Button(action, action: onNext)
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
        }
        .padding(28)
    }

    private func save() {
        store.mutate { snapshot in
            snapshot.preferences.profile.name = name.trimmingCharacters(in: .whitespaces)
            snapshot.preferences.profile.institution = institution.trimmingCharacters(in: .whitespaces)
            snapshot.preferences.sleep.preferredWakeMinute = store.clock.minutesSinceMidnight(wakeTime)
            snapshot.preferences.sleep.preferredBedtimeMinute = store.clock.minutesSinceMidnight(bedTime)
            snapshot.preferences.sleep.targetMinutes = Int(sleepTarget * 60)
            snapshot.preferences.study.dayStartMinute = max(0, store.clock.minutesSinceMidnight(wakeTime))
            snapshot.preferences.study.dayEndMinute = min(1439, store.clock.minutesSinceMidnight(bedTime))
            snapshot.energyProfile = peak.profile
        }
    }

    private func finish() {
        save()
        store.mutate { snapshot in
            snapshot.preferences.profile.onboardingCompleted = true
            if snapshot.semesters.isEmpty {
                snapshot.semesters.append(Semester(
                    name: "This semester",
                    startDate: store.clock.startOfDay(store.now),
                    endDate: store.clock.adding(days: 120, to: store.now)
                ))
            }
        }
        store.replan(reason: "onboarding finished")
        Task { _ = await NotificationService.shared.requestAuthorisation() }
    }
}
