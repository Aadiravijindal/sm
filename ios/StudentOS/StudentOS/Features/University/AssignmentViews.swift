import SwiftUI

struct AssignmentDetailView: View {
    @EnvironmentObject private var store: AppStore
    var assignmentID: UUID

    private var assignment: Assignment? { store.snapshot.assignment(assignmentID) }
    private var stages: [WorkItem] {
        store.snapshot.workItems
            .filter { $0.assignmentID == assignmentID }
            .sorted { ($0.stageIndex ?? 0) < ($1.stageIndex ?? 0) }
    }

    var body: some View {
        List {
            if let assignment {
                SwiftUI.Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(assignment.title).font(.title3.weight(.semibold))
                        HStack {
                            Text("Due \(Format.dayLabel(assignment.dueDate, calendar: store.clock.calendar))")
                            Spacer()
                            if let weight = assignment.weightPercent {
                                Pill(text: "\(Int(weight))% of grade", color: .accentColor)
                            }
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                        if let risk = riskForAssignment() {
                            HStack {
                                RiskBadge(level: risk.level)
                                Text(risk.recommendation ?? "").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !assignment.details.isEmpty {
                    SwiftUI.Section("Brief") { Text(assignment.details).font(.subheadline) }
                }

                SwiftUI.Section("Stages") {
                    ForEach(stages) { stage in
                        StageRow(stage: stage)
                    }
                    if stages.isEmpty {
                        Text("No stages — this is being tracked as one lump of work.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }

                SwiftUI.Section {
                    Button {
                        store.submitAssignment(assignment.id)
                    } label: { Label("Mark as submitted", systemImage: "paperplane") }
                    Button {
                        redecompose()
                    } label: { Label("Rebuild the stage plan", systemImage: "arrow.triangle.2.circlepath") }
                }
            }
        }
        .navigationTitle("Assignment")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func riskForAssignment() -> RiskEngine.Assessment? {
        let ids = Set(stages.map(\.id))
        return store.riskAssessments().filter { ids.contains($0.id) }.max { $0.level < $1.level }
    }

    private func redecompose() {
        guard let assignment else { return }
        store.mutate { snapshot in
            snapshot.workItems.removeAll { $0.assignmentID == assignment.id && $0.loggedMinutes == 0 && $0.status != .done }
            let fresh = AssignmentDecomposer(clock: store.clock).decompose(
                assignment: assignment,
                estimationModel: snapshot.estimation,
                now: store.now
            )
            snapshot.workItems.append(contentsOf: fresh)
            if let index = snapshot.assignments.firstIndex(where: { $0.id == assignment.id }) {
                snapshot.assignments[index].stageTaskIDs = fresh.map(\.id)
            }
        }
        store.replan(reason: "assignment re-decomposed")
    }
}

struct StageRow: View {
    @EnvironmentObject private var store: AppStore
    var stage: WorkItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                store.completeWorkItem(stage.id)
            } label: {
                Image(systemName: stage.status == .done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(stage.status == .done ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(stage.title.components(separatedBy: " — ").last ?? stage.title)
                    .font(.subheadline)
                    .strikethrough(stage.status == .done)
                HStack(spacing: 6) {
                    Text(Format.minutes(stage.estimatedMinutes)).font(.caption).foregroundStyle(.secondary)
                    if let internalDeadline = stage.constraints.deadline {
                        Text("by \(Format.relativeDay(internalDeadline, now: store.now, calendar: store.clock.calendar))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if !stage.constraints.dependsOn.isEmpty {
                        Image(systemName: "arrow.turn.up.right").font(.caption2).foregroundStyle(.tertiary)
                    }
                }
                if stage.progress > 0.02 { ProgressBar(value: stage.progress) }
            }
            Spacer()
            DemandBadge(demand: stage.constraints.demand)
        }
    }
}

struct AssignmentEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var details = ""
    @State private var courseID: UUID?
    @State private var due = Date().addingTimeInterval(7 * 86_400)
    @State private var estimateHours: Double = 4
    @State private var weight: Double = 0
    @State private var decompose = true
    @State private var importance: Importance = .high

    private var preview: WorkBreakdown {
        AssignmentDecomposer.template(
            for: title, details: details,
            totalMinutes: store.snapshot.estimation.corrected(minutes: Int(estimateHours * 60), category: .assignmentWork)
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("What") {
                    TextField("Title", text: $title)
                    Picker("Course", selection: $courseID) {
                        Text("None").tag(UUID?.none)
                        ForEach(store.snapshot.activeCourses) { course in
                            Text(course.displayName).tag(UUID?.some(course.id))
                        }
                    }
                    TextField("Brief", text: $details, axis: .vertical).lineLimit(2...6)
                }

                SwiftUI.Section("When and how big") {
                    DatePicker("Due", selection: $due)
                    VStack(alignment: .leading) {
                        Text("Estimate: \(String(format: "%.1f", estimateHours)) hours")
                        Slider(value: $estimateHours, in: 0.5...40, step: 0.5)
                    }
                    VStack(alignment: .leading) {
                        Text(weight > 0 ? "Worth \(Int(weight))% of the module" : "Weight unknown")
                        Slider(value: $weight, in: 0...100, step: 5)
                    }
                    Picker("Importance", selection: $importance) {
                        ForEach(Importance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }

                SwiftUI.Section {
                    Toggle("Break it into stages", isOn: $decompose.animation())
                    if decompose {
                        ForEach(preview.stages) { stage in
                            HStack {
                                Text(stage.title).font(.caption)
                                Spacer()
                                Text(Format.minutes(stage.minutes)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Plan")
                } footer: {
                    Text("Each stage becomes a real task with its own internal deadline. If one overruns, everything after it is recalculated.")
                }
            }
            .navigationTitle("New assignment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        let assignment = Assignment(
            courseID: courseID,
            title: title,
            details: details,
            dueDate: due,
            weightPercent: weight > 0 ? weight : nil,
            estimatedMinutes: Int(estimateHours * 60),
            importance: importance,
            createdAt: store.now
        )
        store.addAssignment(assignment, decompose: decompose)
        dismiss()
    }
}

struct ExamEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var courseID: UUID?
    @State private var date = Date().addingTimeInterval(14 * 86_400)
    @State private var durationMinutes: Double = 120
    @State private var revisionHours: Double = 12
    @State private var buildProgramme = true

    var body: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("Exam") {
                    TextField("Title", text: $title)
                    Picker("Course", selection: $courseID) {
                        Text("None").tag(UUID?.none)
                        ForEach(store.snapshot.activeCourses) { course in
                            Text(course.displayName).tag(UUID?.some(course.id))
                        }
                    }
                    DatePicker("When", selection: $date)
                    VStack(alignment: .leading) {
                        Text("Length: \(Format.minutes(Int(durationMinutes)))")
                        Slider(value: $durationMinutes, in: 30...300, step: 15)
                    }
                }

                SwiftUI.Section {
                    Toggle("Build a revision programme", isOn: $buildProgramme.animation())
                    if buildProgramme {
                        VStack(alignment: .leading) {
                            Text("Target: \(Int(revisionHours)) hours of revision")
                            Slider(value: $revisionHours, in: 2...60, step: 1)
                        }
                    }
                } footer: {
                    Text("Revision is weighted towards your weakest topics first, so if time runs out the important work has already happened. Past papers are always scheduled near the exam.")
                }
            }
            .navigationTitle("New exam")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var exam = Exam(
                            courseID: courseID,
                            title: title,
                            date: date,
                            durationMinutes: Int(durationMinutes)
                        )
                        exam.targetHoursOfRevision = revisionHours
                        store.addExam(exam, buildProgramme: buildProgramme)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
