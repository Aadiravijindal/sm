import SwiftUI

struct TasksView: View {
    @EnvironmentObject private var store: AppStore
    @State private var filter: Filter = .open
    @State private var editing: WorkItem?

    enum Filter: String, CaseIterable, Identifiable {
        case open = "Open", risk = "At risk", done = "Done"
        var id: String { rawValue }
    }

    var body: some View {
        List {
            SwiftUI.Section {
                Picker("Filter", selection: $filter) {
                    ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if filter == .risk {
                ForEach(store.riskAssessments().filter { $0.level >= .medium }) { assessment in
                    NavigationLink { RiskDetailView(assessment: assessment) } label: {
                        RiskRow(assessment: assessment)
                    }
                }
            } else {
                ForEach(grouped(), id: \.0) { title, items in
                    SwiftUI.Section(title) {
                        ForEach(items) { item in
                            TaskRow(item: item)
                                .contentShape(Rectangle())
                                .onTapGesture { editing = item }
                                .swipeActions(edge: .leading) {
                                    Button {
                                        store.completeWorkItem(item.id)
                                    } label: { Label("Done", systemImage: "checkmark") }
                                        .tint(.green)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        store.deleteWorkItem(item.id)
                                    } label: { Label("Delete", systemImage: "trash") }
                                }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .sheet(item: $editing) { TaskEditor(item: $0) }
        .overlay {
            if grouped().isEmpty && filter != .risk {
                EmptyStateView(
                    symbol: "checklist",
                    title: filter == .open ? "Nothing open" : "Nothing finished yet",
                    message: filter == .open ? "Add work and I'll find the time for it." : "Completed work shows up here."
                )
            }
        }
    }

    private func grouped() -> [(String, [WorkItem])] {
        let items = store.snapshot.workItems.filter { filter == .done ? $0.status == .done : $0.isOpen }
        guard filter != .done else {
            return items.isEmpty ? [] : [("Completed", items.sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) })]
        }

        let now = store.now
        var overdue: [WorkItem] = []
        var today: [WorkItem] = []
        var week: [WorkItem] = []
        var later: [WorkItem] = []
        var undated: [WorkItem] = []

        for item in items {
            guard let deadline = item.deadline else { undated.append(item); continue }
            let days = store.clock.daysBetween(now, deadline)
            if deadline < now { overdue.append(item) }
            else if days == 0 { today.append(item) }
            else if days <= 7 { week.append(item) }
            else { later.append(item) }
        }

        func sorted(_ list: [WorkItem]) -> [WorkItem] {
            list.sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }
        }

        return [
            ("Overdue", sorted(overdue)),
            ("Today", sorted(today)),
            ("This week", sorted(week)),
            ("Later", sorted(later)),
            ("No deadline", undated.sorted { $0.constraints.importance > $1.constraints.importance })
        ].filter { !$0.1.isEmpty }
    }
}

struct TaskRow: View {
    @EnvironmentObject private var store: AppStore
    var item: WorkItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                store.completeWorkItem(item.id)
            } label: {
                Image(systemName: item.status == .done ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.status == .done ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.subheadline.weight(.medium))
                    .strikethrough(item.status == .done)

                HStack(spacing: 6) {
                    if let course = store.snapshot.course(item.courseID) {
                        Text(course.shortName).font(.caption).foregroundStyle(Theme.Palette.course(course.colorHex))
                    }
                    Text(Format.minutes(item.rawRemainingMinutes) + " left").font(.caption).foregroundStyle(.secondary)
                    if let deadline = item.deadline {
                        Text("· \(Format.relativeDay(deadline, now: store.now, calendar: store.clock.calendar))")
                            .font(.caption)
                            .foregroundStyle(deadline < store.now ? Color.red : .secondary)
                    }
                }

                if item.progress > 0.02 {
                    ProgressBar(value: item.progress, color: Theme.Palette.demand(item.constraints.demand))
                        .padding(.top, 2)
                }
            }
            Spacer()
            DemandBadge(demand: item.constraints.demand)
        }
        .padding(.vertical, 2)
    }
}

struct RiskDetailView: View {
    @EnvironmentObject private var store: AppStore
    var assessment: RiskEngine.Assessment

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(assessment.title).font(.title3.weight(.semibold))
                        Spacer()
                        RiskBadge(level: assessment.level)
                    }
                    if let deadline = assessment.deadline {
                        Text("Due \(Format.relativeDay(deadline, now: store.now, calendar: store.clock.calendar)) at \(Format.clock(deadline, calendar: store.clock.calendar))")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .card()

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "The numbers")
                    HStack {
                        LabelledValue(label: "Work left", value: Format.minutes(assessment.remainingMinutes))
                        LabelledValue(label: "Scheduled", value: Format.minutes(assessment.scheduledMinutes))
                        LabelledValue(label: "Free time", value: Format.minutes(assessment.availableMinutes))
                    }
                    ProgressBar(
                        value: Double(assessment.scheduledMinutes) / Double(max(1, assessment.remainingMinutes)),
                        color: Theme.Palette.risk(assessment.level),
                        height: 8
                    )
                }
                .card()

                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Why")
                    ForEach(Array(assessment.reasons.enumerated()), id: \.offset) { _, reason in
                        Text("• \(reason)").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .card()

                if let recommendation = assessment.recommendation {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "What to do")
                        Text(recommendation).font(.subheadline)
                        Button {
                            store.setMode(.deadline)
                        } label: {
                            Label("Switch to deadline mode", systemImage: "flame")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .card()
                }
            }
            .padding(16)
        }
        .background(Color.screenBackground)
        .navigationTitle("Risk")
        .navigationBarTitleDisplayMode(.inline)
    }
}
