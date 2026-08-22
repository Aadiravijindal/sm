import SwiftUI

struct UniversityView: View {
    @EnvironmentObject private var store: AppStore
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable {
        case course, assignment, exam, importTimetable
        var id: String { rawValue }
    }

    var body: some View {
        List {
            if let semester = store.snapshot.currentSemester {
                SwiftUI.Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(semester.name).font(.headline)
                        Text("\(Format.dayLabel(semester.startDate, calendar: store.clock.calendar)) – \(Format.dayLabel(semester.endDate, calendar: store.clock.calendar))")
                            .font(.caption).foregroundStyle(.secondary)
                        let weeks = max(0, store.clock.daysBetween(store.now, semester.endDate) / 7)
                        Text("\(weeks) week\(weeks == 1 ? "" : "s") of teaching left")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            SwiftUI.Section("Today's classes") {
                let classes = store.snapshot.events(on: store.now, clock: store.clock).filter { $0.isRecordable }
                if classes.isEmpty {
                    Text("No classes today.").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ForEach(classes) { event in
                        NavigationLink { ClassSessionView(event: event) } label: { ClassRow(event: event) }
                    }
                }
            }

            SwiftUI.Section("Courses") {
                ForEach(store.snapshot.activeCourses) { course in
                    NavigationLink { CourseDetailView(courseID: course.id) } label: { CourseRow(course: course) }
                }
                Button { sheet = .course } label: { Label("Add course", systemImage: "plus") }
            }

            SwiftUI.Section("Assignments") {
                let open = store.snapshot.assignments.filter(\.isOpen).sorted { $0.dueDate < $1.dueDate }
                if open.isEmpty {
                    Text("Nothing outstanding.").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ForEach(open) { assignment in
                        NavigationLink { AssignmentDetailView(assignmentID: assignment.id) } label: {
                            AssignmentRow(assignment: assignment)
                        }
                    }
                }
                Button { sheet = .assignment } label: { Label("Add assignment", systemImage: "plus") }
            }

            SwiftUI.Section("Exams") {
                let upcoming = store.snapshot.exams.filter { $0.date > store.now }.sorted { $0.date < $1.date }
                if upcoming.isEmpty {
                    Text("No exams scheduled.").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ForEach(upcoming) { exam in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(exam.title).font(.subheadline.weight(.medium))
                                if let course = store.snapshot.course(exam.courseID) {
                                    Text(course.shortName).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            let days = store.clock.daysBetween(store.now, exam.date)
                            Pill(text: days == 0 ? "Today" : "\(days)d", color: days <= 7 ? Theme.Palette.risk(.high) : .secondary)
                        }
                    }
                }
                Button { sheet = .exam } label: { Label("Add exam", systemImage: "plus") }
            }

            SwiftUI.Section {
                Button { sheet = .importTimetable } label: { Label("Import timetable", systemImage: "square.and.arrow.down") }
            } footer: {
                Text("Import an .ics feed from your university portal, or pull from your system calendar. Repeating classes are detected automatically.")
            }
        }
        .navigationTitle("University")
        .sheet(item: $sheet) { destination in
            switch destination {
            case .course: CourseEditor(course: nil)
            case .assignment: AssignmentEditor()
            case .exam: ExamEditor()
            case .importTimetable: TimetableImportView()
            }
        }
    }
}

struct CourseRow: View {
    @EnvironmentObject private var store: AppStore
    var course: Course

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 3)
                .fill(Theme.Palette.course(course.colorHex))
                .frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(course.title).font(.subheadline.weight(.medium))
                let open = store.snapshot.assignments.filter { $0.courseID == course.id && $0.isOpen }.count
                let lectures = store.snapshot.lectures.filter { $0.courseID == course.id }.count
                Text("\(course.code) · \(open) open · \(lectures) recorded")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}

struct ClassRow: View {
    @EnvironmentObject private var store: AppStore
    var event: ScheduledEvent

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title).font(.subheadline.weight(.medium)).strikethrough(event.isCancelled)
                Text("\(Format.range(event.window, calendar: store.clock.calendar))\(event.constraints.location.map { " · \($0.name)" } ?? "")")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if store.snapshot.lectures.contains(where: { $0.eventID == event.id }) {
                Image(systemName: "waveform.circle.fill").foregroundStyle(Color.accentColor)
            } else if event.window.contains(store.tick) {
                Pill(text: "Now", color: .red)
            }
        }
    }
}

struct AssignmentRow: View {
    @EnvironmentObject private var store: AppStore
    var assignment: Assignment

    var body: some View {
        let stages = store.snapshot.workItems.filter { $0.assignmentID == assignment.id }
        let total = stages.reduce(0) { $0 + $1.estimatedMinutes }
        let done = stages.reduce(0) { $0 + min($1.estimatedMinutes, $1.loggedMinutes) }
        let days = store.clock.daysBetween(store.now, assignment.dueDate)

        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(assignment.title).font(.subheadline.weight(.medium))
                Spacer()
                Pill(
                    text: days < 0 ? "Overdue" : (days == 0 ? "Today" : "\(days)d"),
                    color: days <= 2 ? Theme.Palette.risk(.high) : .secondary
                )
            }
            HStack(spacing: 6) {
                if let course = store.snapshot.course(assignment.courseID) {
                    Text(course.shortName).font(.caption).foregroundStyle(Theme.Palette.course(course.colorHex))
                }
                Text("\(stages.count) stages · \(Format.minutes(max(0, total - done))) left")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if total > 0 {
                ProgressBar(value: Double(done) / Double(total))
            }
        }
    }
}
