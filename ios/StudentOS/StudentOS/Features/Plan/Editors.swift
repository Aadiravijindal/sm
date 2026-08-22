import SwiftUI

struct TaskEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var item: WorkItem?

    @State private var title = ""
    @State private var details = ""
    @State private var estimateMinutes: Double = 60
    @State private var hasDeadline = false
    @State private var deadline = Date()
    @State private var importance: Importance = .normal
    @State private var demand: EnergyDemand = .medium
    @State private var category: EventCategory = .study
    @State private var flexibility: Flexibility = .flexible
    @State private var courseID: UUID?
    @State private var splittable = true
    @State private var minChunk: Double = 25
    @State private var maxChunk: Double = 90
    @State private var quickEntry = ""

    var body: some View {
        NavigationStack {
            Form {
                if item == nil {
                    SwiftUI.Section("Quick add") {
                        TextField("essay due next Thursday, about 6 hours", text: $quickEntry, axis: .vertical)
                            .lineLimit(1...3)
                        Button("Parse that") { parseQuickEntry() }
                            .disabled(quickEntry.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                SwiftUI.Section("What") {
                    TextField("Title", text: $title)
                    TextField("Details", text: $details, axis: .vertical).lineLimit(1...4)
                    Picker("Course", selection: $courseID) {
                        Text("None").tag(UUID?.none)
                        ForEach(store.snapshot.activeCourses) { course in
                            Text(course.displayName).tag(UUID?.some(course.id))
                        }
                    }
                    Picker("Kind", selection: $category) {
                        ForEach(EventCategory.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }

                SwiftUI.Section("Effort") {
                    VStack(alignment: .leading) {
                        Text("Estimate: \(Format.minutes(Int(estimateMinutes)))")
                        Slider(value: $estimateMinutes, in: 5...600, step: 5)
                        let corrected = store.snapshot.estimation.corrected(minutes: Int(estimateMinutes), category: category)
                        if corrected != Int(estimateMinutes) {
                            Text("Based on your history I'll plan for \(Format.minutes(corrected)).")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Picker("Demand", selection: $demand) {
                        ForEach(EnergyDemand.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Toggle("Can be split across sessions", isOn: $splittable)
                    if splittable {
                        VStack(alignment: .leading) {
                            Text("Sessions between \(Int(minChunk))m and \(Int(maxChunk))m").font(.caption)
                            HStack {
                                Slider(value: $minChunk, in: 10...90, step: 5)
                                Slider(value: $maxChunk, in: 20...180, step: 5)
                            }
                        }
                    }
                }

                SwiftUI.Section("When") {
                    Toggle("Has a deadline", isOn: $hasDeadline.animation())
                    if hasDeadline {
                        DatePicker("Due", selection: $deadline)
                    }
                    Picker("Importance", selection: $importance) {
                        ForEach(Importance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Picker("Flexibility", selection: $flexibility) {
                        ForEach(Flexibility.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Text(flexibility.explanation).font(.caption).foregroundStyle(.secondary)
                }

                if let item {
                    SwiftUI.Section("Progress") {
                        LabeledContent("Logged", value: Format.minutes(item.loggedMinutes))
                        LabeledContent("Remaining", value: Format.minutes(item.rawRemainingMinutes))
                        Button(role: .destructive) {
                            store.deleteWorkItem(item.id)
                            dismiss()
                        } label: { Text("Delete") }
                    }
                }
            }
            .navigationTitle(item == nil ? "New task" : "Edit task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let item else { deadline = store.clock.endOfDay(store.now); return }
        title = item.title
        details = item.details
        estimateMinutes = Double(item.estimatedMinutes)
        hasDeadline = item.deadline != nil
        deadline = item.deadline ?? store.clock.endOfDay(store.now)
        importance = item.constraints.importance
        demand = item.constraints.demand
        category = item.category
        flexibility = item.constraints.flexibility
        courseID = item.courseID
        splittable = item.constraints.splittable
        minChunk = Double(item.constraints.minChunkMinutes)
        maxChunk = Double(item.constraints.maxChunkMinutes)
    }

    private func parseQuickEntry() {
        let parsed = NaturalLanguageParser(clock: store.clock).parse(quickEntry, now: store.now)
        if let parsedTitle = parsed.arguments["title"]?.stringValue { title = parsedTitle }
        if let minutes = parsed.arguments["estimatedMinutes"]?.intValue { estimateMinutes = Double(minutes) }
        if let due = parsed.arguments["deadline"]?.dateValue ?? parsed.arguments["dueDate"]?.dateValue {
            hasDeadline = true
            deadline = due
        }
        if parsed.intent == .addAssignment {
            category = .assignmentWork
            importance = .high
            demand = .deep
        }
    }

    private func save() {
        var constraints = item?.constraints ?? ConstraintSet()
        constraints.deadline = hasDeadline ? deadline : nil
        constraints.importance = importance
        constraints.demand = demand
        constraints.flexibility = flexibility
        constraints.splittable = splittable
        constraints.minChunkMinutes = Int(minChunk)
        constraints.maxChunkMinutes = max(Int(minChunk), Int(maxChunk))

        if var existing = item {
            existing.title = title
            existing.details = details
            existing.estimatedMinutes = Int(estimateMinutes)
            existing.category = category
            existing.courseID = courseID
            existing.constraints = constraints
            store.updateWorkItem(existing)
        } else {
            store.addWorkItem(WorkItem(
                title: title,
                details: details,
                category: category,
                constraints: constraints,
                estimatedMinutes: Int(estimateMinutes),
                courseID: courseID,
                createdAt: store.now
            ))
        }
        dismiss()
    }
}

struct EventEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var event: ScheduledEvent?

    @State private var title = ""
    @State private var notes = ""
    @State private var start = Date()
    @State private var end = Date().addingTimeInterval(3600)
    @State private var category: EventCategory = .appointment
    @State private var flexibility: Flexibility = .fixed
    @State private var courseID: UUID?
    @State private var location = ""
    @State private var travelBefore: Double = 0
    @State private var repeats = false
    @State private var weekdays: Set<Int> = []
    @State private var repeatUntil = Date().addingTimeInterval(90 * 86_400)
    @State private var quickEntry = ""

    var body: some View {
        NavigationStack {
            Form {
                if event == nil {
                    SwiftUI.Section("Quick add") {
                        TextField("dentist Friday at 4", text: $quickEntry, axis: .vertical)
                            .lineLimit(1...3)
                        Button("Parse that") { parseQuickEntry() }
                            .disabled(quickEntry.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                SwiftUI.Section("What") {
                    TextField("Title", text: $title)
                    Picker("Kind", selection: $category) {
                        ForEach(EventCategory.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Picker("Course", selection: $courseID) {
                        Text("None").tag(UUID?.none)
                        ForEach(store.snapshot.activeCourses) { course in
                            Text(course.displayName).tag(UUID?.some(course.id))
                        }
                    }
                    TextField("Location", text: $location)
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(1...4)
                }

                SwiftUI.Section("When") {
                    DatePicker("Starts", selection: $start)
                    DatePicker("Ends", selection: $end)
                    VStack(alignment: .leading) {
                        Text("Travel before: \(Format.minutes(Int(travelBefore)))").font(.subheadline)
                        Slider(value: $travelBefore, in: 0...90, step: 5)
                    }
                }

                SwiftUI.Section {
                    Picker("Flexibility", selection: $flexibility) {
                        ForEach(Flexibility.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Text(flexibility.explanation).font(.caption).foregroundStyle(.secondary)
                }

                if event == nil {
                    SwiftUI.Section("Repeat") {
                        Toggle("Repeats weekly", isOn: $repeats.animation())
                        if repeats {
                            HStack {
                                ForEach(1...7, id: \.self) { day in
                                    Button(dayLabel(day)) {
                                        if weekdays.contains(day) { weekdays.remove(day) } else { weekdays.insert(day) }
                                    }
                                    .font(.caption)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(weekdays.contains(day) ? Color.accentColor.opacity(0.2) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                                    .buttonStyle(.plain)
                                }
                            }
                            DatePicker("Until", selection: $repeatUntil, displayedComponents: [.date])
                        }
                    }
                }

                if let event {
                    SwiftUI.Section {
                        Button(event.isCancelled ? "Un-cancel" : "Mark as cancelled") {
                            store.cancelEvent(event.id, cancelled: !event.isCancelled)
                            dismiss()
                        }
                        Button(role: .destructive) {
                            store.deleteEvent(event.id)
                            dismiss()
                        } label: { Text("Delete") }
                    }
                }
            }
            .navigationTitle(event == nil ? "New event" : "Edit event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || end <= start)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func dayLabel(_ isoDay: Int) -> String {
        ["M", "T", "W", "T", "F", "S", "S"][isoDay - 1]
    }

    private func load() {
        guard let event else {
            start = store.clock.adding(minutes: 60, to: store.now)
            end = store.clock.adding(minutes: 120, to: store.now)
            return
        }
        title = event.title
        notes = event.notes
        start = event.window.start
        end = event.window.end
        category = event.category
        flexibility = event.constraints.flexibility
        courseID = event.courseID
        location = event.constraints.location?.name ?? ""
        travelBefore = Double(event.travelBeforeMinutes)
    }

    private func parseQuickEntry() {
        let parsed = NaturalLanguageParser(clock: store.clock).parse(quickEntry, now: store.now)
        if let parsedTitle = parsed.arguments["title"]?.stringValue { title = parsedTitle }
        if let parsedStart = parsed.arguments["start"]?.dateValue { start = parsedStart }
        if let parsedEnd = parsed.arguments["end"]?.dateValue { end = parsedEnd }
        if let raw = parsed.arguments["category"]?.stringValue, let parsedCategory = EventCategory(rawValue: raw) {
            category = parsedCategory
        }
        if let raw = parsed.arguments["flexibility"]?.stringValue, let parsedFlex = Flexibility(rawValue: raw) {
            flexibility = parsedFlex
        }
        if end <= start { end = start.addingTimeInterval(3600) }
    }

    private func save() {
        var constraints = event?.constraints ?? ConstraintSet.fixed(demand: category.defaultDemand)
        constraints.flexibility = flexibility
        constraints.demand = category.defaultDemand
        constraints.location = location.isEmpty ? nil : PlaceRef(name: location)

        if repeats && !weekdays.isEmpty && event == nil {
            let series = EventSeries(
                title: title,
                category: category,
                courseID: courseID,
                location: constraints.location,
                rule: RecurrenceRule(
                    frequency: .weekly,
                    weekdays: weekdays,
                    startMinute: store.clock.minutesSinceMidnight(start),
                    durationMinutes: TimeWindow(start: start, end: end).minutes,
                    startDate: store.clock.startOfDay(start),
                    endDate: store.clock.endOfDay(repeatUntil)
                ),
                constraints: constraints
            )
            store.addSeries(series)
            dismiss()
            return
        }

        if var existing = event {
            existing.title = title
            existing.notes = notes
            existing.window = TimeWindow(start: start, end: end)
            existing.category = category
            existing.constraints = constraints
            existing.courseID = courseID
            existing.travelBeforeMinutes = Int(travelBefore)
            store.updateEvent(existing)
        } else {
            store.addEvent(ScheduledEvent(
                title: title,
                notes: notes,
                category: category,
                window: TimeWindow(start: start, end: end),
                constraints: constraints,
                courseID: courseID,
                travelBeforeMinutes: Int(travelBefore)
            ))
        }
        dismiss()
    }
}
