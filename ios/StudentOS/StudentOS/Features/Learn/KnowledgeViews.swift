import SwiftUI

/// The knowledge map. Not a pretty force-directed toy — a browsable dependency
/// tree that answers "what does this rest on, and am I solid on that?".
struct KnowledgeMapView: View {
    @EnvironmentObject private var store: AppStore
    @State private var courseID: UUID?
    @State private var search = ""

    private var concepts: [Concept] {
        let all = store.snapshot.knowledge.concepts.values
            .filter { courseID == nil || $0.courseID == courseID }
            .filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
        return all.sorted { $0.name < $1.name }
    }

    var body: some View {
        List {
            SwiftUI.Section {
                Picker("Course", selection: $courseID) {
                    Text("All courses").tag(UUID?.none)
                    ForEach(store.snapshot.activeCourses) { course in
                        Text(course.displayName).tag(UUID?.some(course.id))
                    }
                }
            }

            if let roots = rootsAndTree(), !roots.isEmpty {
                SwiftUI.Section("Dependency order") {
                    ForEach(roots, id: \.concept.id) { node in
                        NavigationLink { ConceptDetailView(conceptID: node.concept.id) } label: {
                            HStack(spacing: 8) {
                                if node.depth > 0 {
                                    Rectangle().fill(Color.secondary.opacity(0.2))
                                        .frame(width: CGFloat(node.depth) * 12, height: 1)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(node.concept.name).font(.subheadline)
                                    if let course = store.snapshot.course(node.concept.courseID) {
                                        Text(course.shortName).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                MasteryDot(mastery: node.concept.decayedMastery(now: store.now))
                            }
                        }
                    }
                }
            }

            SwiftUI.Section("All concepts") {
                ForEach(concepts) { concept in
                    NavigationLink { ConceptDetailView(conceptID: concept.id) } label: {
                        HStack {
                            Text(concept.name).font(.subheadline)
                            Spacer()
                            MasteryDot(mastery: concept.decayedMastery(now: store.now))
                        }
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Find a concept")
        .navigationTitle("Knowledge map")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if store.snapshot.knowledge.concepts.isEmpty {
                EmptyStateView(
                    symbol: "point.3.connected.trianglepath.dotted",
                    title: "Nothing mapped yet",
                    message: "Add syllabus topics to a course, or record a lecture, and the map builds itself."
                )
            }
        }
    }

    private struct Node {
        var concept: Concept
        var depth: Int
    }

    /// Topological-ish ordering: roots first, then what depends on them.
    private func rootsAndTree() -> [Node]? {
        let graph = store.snapshot.knowledge
        let pool = concepts
        guard pool.count > 1, pool.count < 300 else { return nil }
        let ids = Set(pool.map(\.id))

        var depths: [UUID: Int] = [:]
        func depth(of id: UUID, seen: Set<UUID>) -> Int {
            if let cached = depths[id] { return cached }
            guard !seen.contains(id) else { return 0 }
            let prereqs = graph.prerequisites(of: id).filter { ids.contains($0.id) }
            let value = prereqs.isEmpty ? 0 : 1 + (prereqs.map { depth(of: $0.id, seen: seen.union([id])) }.max() ?? 0)
            depths[id] = value
            return value
        }

        let nodes = pool.map { Node(concept: $0, depth: min(6, depth(of: $0.id, seen: []))) }
        return nodes.sorted { lhs, rhs in
            if lhs.depth != rhs.depth { return lhs.depth < rhs.depth }
            return lhs.concept.name < rhs.concept.name
        }
    }
}

struct MasteryDot: View {
    var mastery: Double
    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text("\(Int(mastery * 100))%")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private var color: Color {
        switch mastery {
        case ..<0.35: return Theme.Palette.risk(.critical)
        case ..<0.6: return Theme.Palette.risk(.medium)
        default: return Theme.Palette.risk(.none)
        }
    }
}

struct ConceptDetailView: View {
    @EnvironmentObject private var store: AppStore
    var conceptID: UUID
    @State private var showingQuiz = false

    private var concept: Concept? { store.snapshot.knowledge.concepts[conceptID] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let concept {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(concept.name).font(.title3.weight(.semibold))
                        if !concept.summary.isEmpty {
                            Text(concept.summary).font(.subheadline).foregroundStyle(.secondary)
                        }
                        HStack {
                            MasteryDot(mastery: concept.decayedMastery(now: store.now))
                            Spacer()
                            if let last = concept.lastReviewedAt {
                                Text("Last reviewed \(Format.relativeDay(last, now: store.now, calendar: store.clock.calendar))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        ProgressBar(value: concept.decayedMastery(now: store.now), height: 8)
                    }
                    .card()

                    diagnosis(concept)
                    relations(concept)
                    lecturesSection(concept)

                    Button {
                        showingQuiz = true
                    } label: {
                        Label("Quiz me on this", systemImage: "questionmark.circle").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    NavigationLink {
                        TutorView(conceptID: conceptID)
                    } label: {
                        Label("Teach me this", systemImage: "person.fill.questionmark").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(16)
            .padding(.bottom, 40)
        }
        .background(Color.screenBackground)
        .navigationTitle("Concept")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingQuiz) {
            QuizView(courseID: concept?.courseID, conceptIDs: [conceptID], lectureID: nil)
        }
    }

    @ViewBuilder
    private func diagnosis(_ concept: Concept) -> some View {
        if let result = KnowledgeGraphBuilder(clock: store.clock).diagnose(
            conceptID: concept.id, graph: store.snapshot.knowledge, now: store.now
        ), !result.weakFoundations.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Why this feels hard")
                Text(result.explanation).font(.subheadline)
                ForEach(result.weakFoundations.prefix(3)) { weak in
                    NavigationLink { ConceptDetailView(conceptID: weak.id) } label: {
                        HStack {
                            Text(weak.name).font(.subheadline)
                            Spacer()
                            MasteryDot(mastery: weak.decayedMastery(now: store.now))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private func relations(_ concept: Concept) -> some View {
        let graph = store.snapshot.knowledge
        let prereqs = graph.prerequisites(of: concept.id)
        let dependents = graph.dependents(of: concept.id)
        if !prereqs.isEmpty || !dependents.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if !prereqs.isEmpty {
                    SectionHeader(title: "Rests on")
                    ForEach(prereqs) { item in
                        NavigationLink { ConceptDetailView(conceptID: item.id) } label: {
                            HStack {
                                Image(systemName: "arrow.down.left").font(.caption).foregroundStyle(.tertiary)
                                Text(item.name).font(.subheadline)
                                Spacer()
                                MasteryDot(mastery: item.decayedMastery(now: store.now))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                if !dependents.isEmpty {
                    SectionHeader(title: "Leads to")
                    ForEach(dependents) { item in
                        NavigationLink { ConceptDetailView(conceptID: item.id) } label: {
                            HStack {
                                Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.tertiary)
                                Text(item.name).font(.subheadline)
                                Spacer()
                                MasteryDot(mastery: item.decayedMastery(now: store.now))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private func lecturesSection(_ concept: Concept) -> some View {
        let lectures = concept.lectureIDs.compactMap { store.snapshot.lecture($0) }
        if !lectures.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Where it came up")
                ForEach(lectures) { lecture in
                    NavigationLink { LectureDetailView(lectureID: lecture.id) } label: {
                        HStack {
                            Text(lecture.title).font(.subheadline)
                            Spacer()
                            Text(Format.dayLabel(lecture.date, calendar: store.clock.calendar))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .card()
        }
    }
}
