import SwiftUI

struct CourseDetailView: View {
    @EnvironmentObject private var store: AppStore
    var courseID: UUID
    @State private var editing = false

    private var course: Course? { store.snapshot.course(courseID) }

    var body: some View {
        List {
            if let course {
                SwiftUI.Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(course.title).font(.title3.weight(.semibold))
                        Text(course.code).font(.subheadline).foregroundStyle(.secondary)
                        if !course.professorIDs.isEmpty {
                            let names = course.professorIDs.compactMap { id in
                                store.snapshot.professors.first { $0.id == id }?.name
                            }
                            Text(names.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                SwiftUI.Section("Mastery") {
                    let concepts = store.snapshot.knowledge.conceptsForCourse(courseID)
                    if concepts.isEmpty {
                        Text("Record a lecture or add syllabus topics and this fills in.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        let average = concepts.map { $0.decayedMastery(now: store.now) }.reduce(0, +) / Double(concepts.count)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("\(concepts.count) concepts").font(.subheadline)
                                Spacer()
                                Text("\(Int(average * 100))% average").font(.subheadline.weight(.medium))
                            }
                            ProgressBar(value: average, color: Theme.Palette.course(course.colorHex), height: 8)
                        }
                        ForEach(concepts.sorted { $0.decayedMastery(now: store.now) < $1.decayedMastery(now: store.now) }.prefix(5)) { concept in
                            NavigationLink { ConceptDetailView(conceptID: concept.id) } label: {
                                HStack {
                                    Text(concept.name).font(.subheadline)
                                    Spacer()
                                    Text("\(Int(concept.decayedMastery(now: store.now) * 100))%")
                                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                SwiftUI.Section("Lectures") {
                    let lectures = store.snapshot.lectures.filter { $0.courseID == courseID }.sorted { $0.date > $1.date }
                    if lectures.isEmpty {
                        Text("Nothing recorded yet.").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(lectures) { lecture in
                            NavigationLink { LectureDetailView(lectureID: lecture.id) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(lecture.title).font(.subheadline.weight(.medium))
                                    Text(Format.dayLabel(lecture.date, calendar: store.clock.calendar))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                SwiftUI.Section("Assignments") {
                    let assignments = store.snapshot.assignments.filter { $0.courseID == courseID }.sorted { $0.dueDate < $1.dueDate }
                    if assignments.isEmpty {
                        Text("None.").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(assignments) { assignment in
                            NavigationLink { AssignmentDetailView(assignmentID: assignment.id) } label: {
                                AssignmentRow(assignment: assignment)
                            }
                        }
                    }
                }

                if !course.syllabusTopics.isEmpty {
                    SwiftUI.Section("Syllabus") {
                        ForEach(Array(course.syllabusTopics.enumerated()), id: \.offset) { index, topic in
                            Text("\(index + 1). \(topic)").font(.subheadline)
                        }
                    }
                }
            }
        }
        .navigationTitle(course?.shortName ?? "Course")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { Button("Edit") { editing = true } }
        }
        .sheet(isPresented: $editing) { CourseEditor(course: course) }
    }
}

struct CourseEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var course: Course?

    @State private var code = ""
    @State private var title = ""
    @State private var colorHex = "#5B8CEA"
    @State private var priority: Importance = .normal
    @State private var syllabus = ""
    @State private var professorName = ""

    private let palette = ["#5B8CEA", "#E2725B", "#5FA87C", "#B06BC4", "#D8A331", "#4C9DB5", "#C85C8E", "#7A7F8A"]

    var body: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("Course") {
                    TextField("Code (e.g. CS2040)", text: $code)
                        .textInputAutocapitalization(.characters)
                    TextField("Title", text: $title)
                    Picker("Priority", selection: $priority) {
                        ForEach(Importance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }

                SwiftUI.Section("Colour") {
                    HStack {
                        ForEach(palette, id: \.self) { hex in
                            Button {
                                colorHex = hex
                            } label: {
                                Circle()
                                    .fill(Theme.Palette.course(hex))
                                    .frame(width: 28, height: 28)
                                    .overlay(Circle().stroke(Color.primary, lineWidth: colorHex == hex ? 2 : 0))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                SwiftUI.Section("Lecturer") {
                    TextField("Name", text: $professorName)
                }

                SwiftUI.Section {
                    TextField("One topic per line", text: $syllabus, axis: .vertical)
                        .lineLimit(4...12)
                } header: {
                    Text("Syllabus topics")
                } footer: {
                    Text("Listed in teaching order, these seed your knowledge map with prerequisites before you've recorded a single lecture.")
                }

                if let course {
                    SwiftUI.Section {
                        Button(role: .destructive) {
                            store.deleteCourse(course.id)
                            dismiss()
                        } label: { Text("Delete course") }
                    }
                }
            }
            .navigationTitle(course == nil ? "New course" : "Edit course")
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
        guard let course else { return }
        code = course.code
        title = course.title
        colorHex = course.colorHex
        priority = course.priority
        syllabus = course.syllabusTopics.joined(separator: "\n")
        professorName = course.professorIDs.compactMap { id in
            store.snapshot.professors.first { $0.id == id }?.name
        }.joined(separator: ", ")
    }

    private func save() {
        let topics = syllabus
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var professorIDs: [UUID] = course?.professorIDs ?? []
        let trimmedProfessor = professorName.trimmingCharacters(in: .whitespaces)
        if !trimmedProfessor.isEmpty {
            if let existing = store.snapshot.professors.first(where: { $0.name.caseInsensitiveCompare(trimmedProfessor) == .orderedSame }) {
                professorIDs = [existing.id]
            } else {
                let professor = Professor(name: trimmedProfessor)
                store.mutate { $0.professors.append(professor) }
                professorIDs = [professor.id]
            }
        }

        if var existing = course {
            existing.code = code
            existing.title = title
            existing.colorHex = colorHex
            existing.priority = priority
            existing.syllabusTopics = topics
            existing.professorIDs = professorIDs
            store.updateCourse(existing)
        } else {
            store.addCourse(Course(
                code: code,
                title: title,
                colorHex: colorHex,
                professorIDs: professorIDs,
                semesterID: store.snapshot.currentSemester?.id,
                syllabusTopics: topics,
                priority: priority
            ))
        }
        dismiss()
    }
}
