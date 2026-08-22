import SwiftUI

struct PlanView: View {
    @EnvironmentObject private var store: AppStore
    @State private var tab: Segment = .today
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable {
        case task, event
        var id: String { rawValue }
    }

    enum Segment: String, CaseIterable, Identifiable {
        case today = "Today"
        case calendar = "Calendar"
        case tasks = "Tasks"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("View", selection: $tab) {
                ForEach(Segment.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            switch tab {
            case .today: DayAgendaView()
            case .calendar: CalendarScreen()
            case .tasks: TasksView()
            }
        }
        .background(Color.screenBackground)
        .navigationTitle("Plan")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Button { sheet = .task } label: { Label("Task", systemImage: "checkmark.circle") }
                    Button { sheet = .event } label: { Label("Event", systemImage: "calendar.badge.plus") }
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $sheet) { destination in
            switch destination {
            case .task: TaskEditor(item: nil)
            case .event: EventEditor(event: nil)
            }
        }
    }
}

/// The adaptive agenda for a single day, with reality folded in.
struct DayAgendaView: View {
    @EnvironmentObject private var store: AppStore
    @State private var date = Date()

    private var plan: DayPlan? { store.snapshot.plan(for: date, clock: store.clock) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                dayStrip

                if let plan {
                    summaryCard(plan)
                    blocksCard(plan)
                    if !plan.deferred.isEmpty { deferredCard(plan) }
                    if !plan.changes.isEmpty { changesCard(plan) }
                } else {
                    EmptyStateView(
                        symbol: "calendar",
                        title: "No plan for this day yet",
                        message: "Plans are generated for the next seven days as things change."
                    )
                    .card()
                }
            }
            .padding(16)
            .padding(.bottom, 40)
        }
        .refreshable { store.replan(reason: "timeline refresh") }
    }

    private var dayStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.clock.days(from: store.clock.adding(days: -2, to: store.now), count: 12), id: \.self) { day in
                    Button {
                        withAnimation(.snappy) { date = day }
                    } label: {
                        VStack(spacing: 3) {
                            Text(Format.weekdayShort(day, calendar: store.clock.calendar))
                                .font(.caption2)
                            Text("\(store.clock.calendar.component(.day, from: day))")
                                .font(.headline.monospacedDigit())
                        }
                        .frame(width: 46, height: 54)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(store.clock.isSameDay(day, date) ? Color.accentColor : Color.cardBackground)
                        )
                        .foregroundStyle(store.clock.isSameDay(day, date) ? Color.white : Color.primary)
                        .overlay(alignment: .bottom) {
                            if store.clock.isSameDay(day, store.now) {
                                Circle().fill(Color.accentColor).frame(width: 4, height: 4).offset(y: 4)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func summaryCard(_ plan: DayPlan) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Format.relativeDay(plan.date, now: store.now, calendar: store.clock.calendar))
                    .font(.headline)
                Spacer()
                ModeBadge(mode: plan.mode)
            }
            Text(plan.summary).font(.subheadline).foregroundStyle(.secondary)
            HStack {
                LabelledValue(label: "Work", value: Format.minutes(plan.workMinutes))
                LabelledValue(
                    label: "Done",
                    value: Format.minutes(plan.blocks.reduce(0) { $0 + $1.completedMinutes }),
                    color: .green
                )
                if let sleep = plan.sleepWindow {
                    LabelledValue(label: "Sleep", value: Format.minutes(sleep.minutes))
                }
            }
        }
        .card()
    }

    private func blocksCard(_ plan: DayPlan) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(plan.blocks.sorted { $0.window.start < $1.window.start }) { block in
                BlockRow(block: block)
                if block.id != plan.blocks.sorted(by: { $0.window.start < $1.window.start }).last?.id {
                    Divider().padding(.leading, 62)
                }
            }
            if plan.blocks.isEmpty {
                Text("Nothing scheduled. That is sometimes correct.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            }
        }
        .card(padding: 12)
    }

    private func deferredCard(_ plan: DayPlan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Not today", subtitle: "Deliberately left out, not forgotten")
            ForEach(plan.deferred) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.subheadline.weight(.medium))
                    Text(item.reason).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .card()
    }

    private func changesCard(_ plan: DayPlan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "What changed")
            ForEach(plan.changes.prefix(6)) { change in
                Text("\(change.title) — \(change.detail.lowercased())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .card()
    }
}

struct BlockRow: View {
    @EnvironmentObject private var store: AppStore
    var block: ScheduleBlock
    var compact: Bool = false
    @State private var showingDetail = false

    var body: some View {
        Button {
            showingDetail = true
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Format.clock(block.window.start, calendar: store.clock.calendar))
                        .font(.caption.monospacedDigit().weight(.medium))
                    Text(Format.minutes(block.minutes))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
                .frame(width: 46, alignment: .trailing)

                RoundedRectangle(cornerRadius: 2)
                    .fill(Theme.Palette.demand(block.demand))
                    .frame(width: 3)
                    .opacity(block.outcome == .skipped || block.outcome == .missed ? 0.3 : 1)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(block.title)
                            .font(.subheadline.weight(.medium))
                            .strikethrough(block.outcome == .completed)
                            .foregroundStyle(block.outcome == .skipped || block.outcome == .missed ? .secondary : .primary)
                        if block.isLocked { Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.tertiary) }
                    }
                    HStack(spacing: 6) {
                        if let course = store.snapshot.course(block.courseID) {
                            Text(course.shortName).font(.caption).foregroundStyle(Theme.Palette.course(course.colorHex))
                        }
                        Text(block.category.title).font(.caption).foregroundStyle(.secondary)
                        if block.outcome != .planned {
                            Text(outcomeLabel).font(.caption).foregroundStyle(outcomeColor)
                        }
                    }
                    if !compact && !block.rationale.isEmpty {
                        Text(block.rationale.prefix(2).joined(separator: " · "))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if block.outcome == .planned && block.window.end < store.tick {
                    Image(systemName: "questionmark.circle").font(.caption).foregroundStyle(.orange)
                }
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingDetail) { BlockDetailSheet(block: block) }
    }

    private var outcomeLabel: String {
        switch block.outcome {
        case .completed: return "Done"
        case .partiallyCompleted: return "Partly done"
        case .skipped: return "Skipped"
        case .missed: return "Missed"
        case .inProgress: return "In progress"
        case .cancelled: return "Cancelled"
        case .planned: return ""
        }
    }

    private var outcomeColor: Color {
        switch block.outcome {
        case .completed: return .green
        case .partiallyCompleted: return .orange
        case .skipped, .missed: return .secondary
        default: return .secondary
        }
    }
}

struct BlockDetailSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var block: ScheduleBlock
    @State private var loggedMinutes: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("When", value: Format.range(block.window, calendar: store.clock.calendar))
                    LabeledContent("Length", value: Format.minutes(block.minutes))
                    LabeledContent("Demand", value: block.demand.title)
                    LabeledContent("Flexibility", value: block.flexibility.title)
                    if let course = store.snapshot.course(block.courseID) {
                        LabeledContent("Course", value: course.displayName)
                    }
                }

                if !block.rationale.isEmpty {
                    Section("Why this is here") {
                        ForEach(Array(block.rationale.enumerated()), id: \.offset) { _, reason in
                            Text(reason).font(.subheadline)
                        }
                    }
                }

                Section("What actually happened") {
                    Button {
                        store.setBlockOutcome(block.id, outcome: .completed, completedMinutes: block.minutes)
                        dismiss()
                    } label: { Label("I did all of it", systemImage: "checkmark.circle") }

                    VStack(alignment: .leading) {
                        Text("I did \(Format.minutes(Int(loggedMinutes)))").font(.subheadline)
                        Slider(value: $loggedMinutes, in: 0...Double(block.minutes), step: 5)
                        Button("Log that") {
                            store.setBlockOutcome(block.id, outcome: .partiallyCompleted, completedMinutes: Int(loggedMinutes))
                            dismiss()
                        }
                        .disabled(loggedMinutes < 1)
                    }

                    Button(role: .destructive) {
                        store.setBlockOutcome(block.id, outcome: .skipped)
                        dismiss()
                    } label: { Label("Didn't happen", systemImage: "xmark.circle") }
                }

                Section {
                    Toggle("Pin this in place", isOn: Binding(
                        get: { block.isLocked },
                        set: { store.lockBlock(block.id, locked: $0) }
                    ))
                } footer: {
                    Text("Pinned blocks are never moved when the schedule is rebuilt.")
                }
            }
            .navigationTitle(block.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear { loggedMinutes = Double(block.completedMinutes) }
        }
    }
}
