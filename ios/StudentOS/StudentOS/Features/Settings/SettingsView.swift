import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var assistant: AssistantService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("You") {
                    TextField("Name", text: binding(\.profile.name))
                    TextField("Institution", text: binding(\.profile.institution))
                    NavigationLink("Places") { PlacesSettings() }
                }

                SwiftUI.Section("How you work") {
                    NavigationLink("Study preferences") { StudySettings() }
                    NavigationLink("Sleep") { SleepSettings() }
                    NavigationLink("Notifications") { NotificationSettings() }
                }

                SwiftUI.Section("Mode") {
                    Picker("Force a mode", selection: Binding(
                        get: { store.snapshot.modeOverride },
                        set: { store.setMode($0) }
                    )) {
                        Text("Automatic").tag(DayMode?.none)
                        ForEach(DayMode.allCases, id: \.self) { mode in
                            Text(mode.title).tag(DayMode?.some(mode))
                        }
                    }
                    Text("Right now: \(store.currentMode.title). \(store.currentMode.blurb)")
                        .font(.caption).foregroundStyle(.secondary)
                }

                SwiftUI.Section("AI") {
                    NavigationLink("AI and privacy") { AISettings() }
                    LabeledContent("Currently using", value: assistant.activeProviderLabel)
                }

                SwiftUI.Section("Your data") {
                    NavigationLink("Privacy and storage") { PrivacySettings() }
                }

                SwiftUI.Section {
                    Button("Rebuild my schedule now") { store.replan(reason: "manual") }
                    if store.canUndo {
                        Button("Undo the last change") { store.undo() }
                    }
                } footer: {
                    if let last = store.snapshot.lastPlannedAt {
                        Text("Last rebuilt \(Format.clock(last, calendar: store.clock.calendar)).")
                    }
                }

                SwiftUI.Section {
                    LabeledContent("Version", value: "1.0")
                } footer: {
                    Text("StudentOS plans on device. Nothing is uploaded unless you turn cloud processing on.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func binding(_ keyPath: WritableKeyPath<Preferences, String>) -> Binding<String> {
        Binding(
            get: { store.snapshot.preferences[keyPath: keyPath] },
            set: { value in store.mutate { $0.preferences[keyPath: keyPath] = value } }
        )
    }
}

struct StudySettings: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Form {
            SwiftUI.Section("Your day") {
                minuteRow("Day starts", keyPath: \.study.dayStartMinute)
                minuteRow("Day ends", keyPath: \.study.dayEndMinute)
            }

            SwiftUI.Section("Sessions") {
                intRow("Preferred session", keyPath: \.study.preferredSessionMinutes, range: 15...120, step: 5, unit: "m")
                intRow("Break between sessions", keyPath: \.study.breakMinutes, range: 0...30, step: 5, unit: "m")
                intRow("Max deep work a day", keyPath: \.study.maxDeepWorkMinutesPerDay, range: 60...600, step: 30, unit: "m")
                intRow("Max total work a day", keyPath: \.study.maxTotalWorkMinutesPerDay, range: 60...720, step: 30, unit: "m")
            }

            SwiftUI.Section("Meals and travel") {
                Toggle("Protect meal times", isOn: bool(\.study.protectMealTimes))
                minuteRow("Lunch", keyPath: \.study.lunchMinute)
                minuteRow("Dinner", keyPath: \.study.dinnerMinute)
                intRow("Commute to campus", keyPath: \.study.commuteMinutesToCampus, range: 0...120, step: 5, unit: "m")
            }

            SwiftUI.Section("Automation") {
                Toggle("Schedule revision automatically", isOn: bool(\.study.autoScheduleRevision))
                Toggle("Break assignments into stages", isOn: bool(\.study.autoDecomposeAssignments))
                Toggle("Use weekends to catch up", isOn: bool(\.study.allowWeekendCatchUp))
            }

            SwiftUI.Section("Days off") {
                ForEach(1...7, id: \.self) { day in
                    Toggle(dayName(day), isOn: Binding(
                        get: { store.snapshot.preferences.study.protectedWeekdays.contains(day) },
                        set: { on in
                            store.mutate { snapshot in
                                if on { snapshot.preferences.study.protectedWeekdays.insert(day) }
                                else { snapshot.preferences.study.protectedWeekdays.remove(day) }
                            }
                            store.replan(reason: "days off changed")
                        }
                    ))
                }
            }
        }
        .navigationTitle("Study")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func dayName(_ iso: Int) -> String {
        ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][iso - 1]
    }

    private func bool(_ keyPath: WritableKeyPath<Preferences, Bool>) -> Binding<Bool> {
        Binding(
            get: { store.snapshot.preferences[keyPath: keyPath] },
            set: { value in
                store.mutate { $0.preferences[keyPath: keyPath] = value }
                store.replan(reason: "preference changed")
            }
        )
    }

    @ViewBuilder
    private func intRow(_ title: String, keyPath: WritableKeyPath<Preferences, Int>, range: ClosedRange<Int>, step: Int, unit: String) -> some View {
        let binding = Binding<Double>(
            get: { Double(store.snapshot.preferences[keyPath: keyPath]) },
            set: { value in store.mutate { $0.preferences[keyPath: keyPath] = Int(value) } }
        )
        VStack(alignment: .leading) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text("\(store.snapshot.preferences[keyPath: keyPath])\(unit)")
                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            Slider(value: binding, in: Double(range.lowerBound)...Double(range.upperBound), step: Double(step))
        }
    }

    @ViewBuilder
    private func minuteRow(_ title: String, keyPath: WritableKeyPath<Preferences, Int>) -> some View {
        let binding = Binding<Date>(
            get: { store.clock.date(onDayOf: store.now, minutesSinceMidnight: store.snapshot.preferences[keyPath: keyPath]) },
            set: { date in
                store.mutate { $0.preferences[keyPath: keyPath] = store.clock.minutesSinceMidnight(date) }
                store.replan(reason: "day bounds changed")
            }
        )
        DatePicker(title, selection: binding, displayedComponents: [.hourAndMinute])
    }
}

struct SleepSettings: View {
    @EnvironmentObject private var store: AppStore
    @State private var loggedHours: Double = 7

    var body: some View {
        Form {
            SwiftUI.Section {
                let debt = store.snapshot.preferences.sleep.debtMinutes(
                    records: store.snapshot.sleepRecords, now: store.now, clock: store.clock
                )
                LabeledContent("Rolling sleep debt", value: Format.minutes(debt))
                let depletion = store.snapshot.preferences.sleep.depletion(
                    records: store.snapshot.sleepRecords, now: store.now, clock: store.clock
                )
                ProgressBar(value: depletion, color: Theme.Palette.risk(depletion > 0.5 ? .high : .low), height: 8)
            } footer: {
                Text("Sleep is a constraint, not a resource. When you're in debt, StudentOS cuts your workload rather than moving it into the night.")
            }

            SwiftUI.Section("Log last night") {
                VStack(alignment: .leading) {
                    Text("\(String(format: "%.1f", loggedHours)) hours")
                    Slider(value: $loggedHours, in: 0...12, step: 0.25)
                }
                Button("Log it") {
                    store.logSleep(minutes: Int(loggedHours * 60))
                }
            }

            SwiftUI.Section("Targets") {
                hoursRow("Nightly target", keyPath: \.sleep.targetMinutes, range: 5...10)
                hoursRow("Absolute floor", keyPath: \.sleep.minimumMinutes, range: 4...9)
                timeRow("Preferred bedtime", keyPath: \.sleep.preferredBedtimeMinute)
                timeRow("Preferred wake", keyPath: \.sleep.preferredWakeMinute)
            }

            SwiftUI.Section("Recent nights") {
                ForEach(store.snapshot.sleepRecords.sorted { $0.date > $1.date }.prefix(7)) { record in
                    HStack {
                        Text(Format.relativeDay(record.date, now: store.now, calendar: store.clock.calendar)).font(.subheadline)
                        Spacer()
                        Text(Format.minutes(record.minutes)).font(.subheadline.monospacedDigit())
                            .foregroundStyle(record.minutes < store.snapshot.preferences.sleep.targetMinutes ? Color.orange : Color.secondary)
                    }
                }
            }
        }
        .navigationTitle("Sleep")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func hoursRow(_ title: String, keyPath: WritableKeyPath<Preferences, Int>, range: ClosedRange<Double>) -> some View {
        let binding = Binding<Double>(
            get: { Double(store.snapshot.preferences[keyPath: keyPath]) / 60 },
            set: { value in
                store.mutate { $0.preferences[keyPath: keyPath] = Int(value * 60) }
                store.replan(reason: "sleep target changed")
            }
        )
        VStack(alignment: .leading) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text(Format.minutes(store.snapshot.preferences[keyPath: keyPath]))
                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            Slider(value: binding, in: range, step: 0.25)
        }
    }

    @ViewBuilder
    private func timeRow(_ title: String, keyPath: WritableKeyPath<Preferences, Int>) -> some View {
        let binding = Binding<Date>(
            get: { store.clock.date(onDayOf: store.now, minutesSinceMidnight: store.snapshot.preferences[keyPath: keyPath]) },
            set: { date in
                store.mutate { $0.preferences[keyPath: keyPath] = store.clock.minutesSinceMidnight(date) }
                store.replan(reason: "sleep window changed")
            }
        )
        DatePicker(title, selection: binding, displayedComponents: [.hourAndMinute])
    }
}

struct NotificationSettings: View {
    @EnvironmentObject private var store: AppStore
    @State private var authorised: Bool?

    var body: some View {
        Form {
            SwiftUI.Section {
                Toggle("Notifications", isOn: bool(\.notifications.enabled))
                if authorised == false {
                    Text("iOS has notifications turned off for StudentOS. Enable them in the system Settings app.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            SwiftUI.Section("What to send") {
                Toggle("Before each planned block", isOn: bool(\.notifications.blockStartReminders))
                Toggle("Before classes", isOn: bool(\.notifications.classReminders))
                Toggle("Deadline risk warnings", isOn: bool(\.notifications.deadlineRiskAlerts))
                Toggle("Bedtime nudge when in sleep debt", isOn: bool(\.notifications.bedtimeNudge))
                Toggle("Reviews due", isOn: bool(\.notifications.reviewDue))
            }
            SwiftUI.Section("Daily") {
                Toggle("Morning brief", isOn: bool(\.study.wantsMorningBrief))
                Toggle("Evening review", isOn: bool(\.study.wantsEveningReview))
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            authorised = await NotificationService.shared.requestAuthorisation()
            await NotificationService.shared.reschedule(from: store.snapshot, clock: store.clock)
        }
    }

    private func bool(_ keyPath: WritableKeyPath<Preferences, Bool>) -> Binding<Bool> {
        Binding(
            get: { store.snapshot.preferences[keyPath: keyPath] },
            set: { value in
                store.mutate { $0.preferences[keyPath: keyPath] = value }
                Task { await NotificationService.shared.reschedule(from: store.snapshot, clock: store.clock) }
            }
        )
    }
}

struct PlacesSettings: View {
    @EnvironmentObject private var store: AppStore
    @State private var home = ""
    @State private var campus = ""

    var body: some View {
        Form {
            SwiftUI.Section("Where you are usually") {
                TextField("Home", text: $home)
                TextField("Campus", text: $campus)
                Button("Save") {
                    store.mutate { snapshot in
                        snapshot.preferences.profile.homePlace = home.isEmpty ? nil : PlaceRef(name: home, zone: "home")
                        snapshot.preferences.profile.campusPlace = campus.isEmpty ? nil : PlaceRef(name: campus, zone: "campus")
                    }
                }
            }
        }
        .navigationTitle("Places")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            home = store.snapshot.preferences.profile.homePlace?.name ?? ""
            campus = store.snapshot.preferences.profile.campusPlace?.name ?? ""
        }
    }
}
