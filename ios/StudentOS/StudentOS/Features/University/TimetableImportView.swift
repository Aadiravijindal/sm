import SwiftUI
import UniformTypeIdentifiers

struct TimetableImportView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var urlText = ""
    @State private var pastedICS = ""
    @State private var importingFile = false
    @State private var result: TimetableImporter.ImportResult?
    @State private var busy = false
    @State private var error: String?
    @State private var calendarAccessGranted = false

    var body: some View {
        NavigationStack {
            Form {
                if let result {
                    resultSections(result)
                } else {
                    sourceSections
                }
            }
            .navigationTitle("Import timetable")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                if let result {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Import") { apply(result) }
                    }
                }
            }
            .fileImporter(isPresented: $importingFile, allowedContentTypes: [UTType(filenameExtension: "ics") ?? .data]) { outcome in
                switch outcome {
                case .success(let url):
                    loadFile(url)
                case .failure(let failure):
                    error = failure.localizedDescription
                }
            }
            .overlay { if busy { ProgressView().controlSize(.large) } }
        }
    }

    @ViewBuilder
    private var sourceSections: some View {
        SwiftUI.Section {
            TextField("https://…/timetable.ics", text: $urlText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            Button("Fetch and preview") { Task { await fetch() } }
                .disabled(URL(string: urlText) == nil || urlText.isEmpty)
        } header: {
            Text("From a calendar feed")
        } footer: {
            Text("Most university portals publish an .ics subscription link. Repeating classes are detected and stored as a single recurring series.")
        }

        SwiftUI.Section("From a file") {
            Button("Choose an .ics file") { importingFile = true }
        }

        SwiftUI.Section("From your system calendar") {
            Button("Import the next 120 days") { Task { await importFromEventKit() } }
        }

        SwiftUI.Section("Paste it") {
            TextField("BEGIN:VCALENDAR…", text: $pastedICS, axis: .vertical)
                .lineLimit(3...10)
                .font(.caption.monospaced())
            Button("Preview") { parse(pastedICS) }
                .disabled(pastedICS.count < 20)
        }

        if let error {
            SwiftUI.Section { Text(error).font(.caption).foregroundStyle(.red) }
        }
    }

    @ViewBuilder
    private func resultSections(_ result: TimetableImporter.ImportResult) -> some View {
        SwiftUI.Section("Found") {
            LabeledContent("Recurring classes", value: "\(result.series.count)")
            LabeledContent("One-off events", value: "\(result.events.count)")
            LabeledContent("New courses", value: "\(result.courses.count)")
        }

        if !result.series.isEmpty {
            SwiftUI.Section("Weekly classes") {
                ForEach(result.series) { series in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(series.title).font(.subheadline.weight(.medium))
                        Text(describe(series)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }

        if !result.courses.isEmpty {
            SwiftUI.Section("Courses detected") {
                ForEach(result.courses) { course in
                    Text(course.displayName).font(.subheadline)
                }
            }
        }

        if !result.warnings.isEmpty {
            SwiftUI.Section("Warnings") {
                ForEach(Array(result.warnings.enumerated()), id: \.offset) { _, warning in
                    Text(warning).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func describe(_ series: EventSeries) -> String {
        let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let days = series.rule.weekdays.sorted().compactMap { names[safe: $0 - 1] }.joined(separator: ", ")
        let start = store.clock.date(onDayOf: store.now, minutesSinceMidnight: series.rule.startMinute)
        return "\(days) at \(Format.clock(start, calendar: store.clock.calendar)) · \(Format.minutes(series.rule.durationMinutes))"
    }

    // MARK: - Loading

    private func fetch() async {
        guard let url = URL(string: urlText) else { return }
        busy = true
        defer { busy = false }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let text = String(data: data, encoding: .utf8) else {
                error = "That feed isn't readable text."
                return
            }
            parse(text)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func loadFile(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            error = "Could not read that file."
            return
        }
        parse(text)
    }

    private func parse(_ text: String) {
        error = nil
        result = TimetableImporter(clock: store.clock).importICS(text, existingCourses: store.snapshot.courses)
    }

    private func importFromEventKit() async {
        busy = true
        defer { busy = false }
        let service = CalendarImportService(clock: store.clock)
        guard await service.requestAccess() else {
            error = "Calendar access was declined. You can still import an .ics file."
            return
        }
        calendarAccessGranted = true
        let events = service.importEvents(
            from: [],
            start: store.clock.startOfDay(store.now),
            days: 120,
            existing: store.snapshot.events,
            courses: store.snapshot.courses
        )
        let (series, leftovers) = TimetableImporter(clock: store.clock).collapseIntoSeries(events)
        result = TimetableImporter.ImportResult(series: series, events: leftovers, courses: [], warnings: [])
    }

    private func apply(_ result: TimetableImporter.ImportResult) {
        store.mutate { snapshot in
            snapshot.courses.append(contentsOf: result.courses)
            snapshot.series.append(contentsOf: result.series)
            snapshot.events.append(contentsOf: result.events)
        }
        store.materialiseSeries()
        store.replan(reason: "timetable imported")
        dismiss()
    }
}
