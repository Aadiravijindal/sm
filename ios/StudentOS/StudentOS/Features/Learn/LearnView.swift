import SwiftUI

struct LearnView: View {
    @EnvironmentObject private var store: AppStore
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable {
        case quiz, review
        var id: String { rawValue }
    }

    private var dueReviews: [ReviewItem] {
        store.snapshot.reviewItems.filter { $0.isDue(now: store.now) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                reviewCard
                weakSpots
                lectures
                quickActions
            }
            .padding(16)
            .padding(.bottom, 40)
        }
        .background(Color.screenBackground)
        .navigationTitle("Learn")
        .sheet(item: $sheet) { destination in
            switch destination {
            case .quiz: QuizView(courseID: nil, conceptIDs: [], lectureID: nil)
            case .review: ReviewSessionView(items: dueReviews)
            }
        }
    }

    private var reviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Due for review").font(.headline)
                    Text(dueReviews.isEmpty ? "Nothing due — you're current." : "\(dueReviews.count) topic\(dueReviews.count == 1 ? "" : "s"), about \(Format.minutes(dueReviews.reduce(0) { $0 + $1.estimatedMinutes }))")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.title2)
                    .foregroundStyle(dueReviews.isEmpty ? Color.secondary : Color.accentColor)
            }
            if !dueReviews.isEmpty {
                Button {
                    sheet = .review
                } label: {
                    Label("Start review", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .card()
    }

    @ViewBuilder
    private var weakSpots: some View {
        let weak = store.weakestConcepts(limit: 5)
        if !weak.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Weakest topics", subtitle: "From your quizzes and reviews")
                ForEach(weak) { concept in
                    NavigationLink { ConceptDetailView(conceptID: concept.id) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(concept.name).font(.subheadline.weight(.medium))
                                if let course = store.snapshot.course(concept.courseID) {
                                    Text(course.shortName).font(.caption).foregroundStyle(.secondary)
                                }
                                ProgressBar(
                                    value: concept.decayedMastery(now: store.now),
                                    color: Theme.Palette.risk(concept.decayedMastery(now: store.now) < 0.4 ? .high : .medium)
                                )
                            }
                            Spacer()
                            Text("\(Int(concept.decayedMastery(now: store.now) * 100))%")
                                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private var lectures: some View {
        let recent = store.snapshot.lectures.sorted { $0.date > $1.date }.prefix(6)
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Recent lectures")
            if recent.isEmpty {
                Text("Record a class from the University tab and it appears here as notes, concepts and revision.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(Array(recent)) { lecture in
                    NavigationLink { LectureDetailView(lectureID: lecture.id) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(lecture.title).font(.subheadline.weight(.medium))
                                Text("\(Format.relativeDay(lecture.date, now: store.now, calendar: store.clock.calendar)) · \(Format.minutes(Int(lecture.durationSeconds / 60)))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !lecture.isReady {
                                Pill(text: lecture.processingState.rawValue, color: .orange)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    if lecture.id != recent.last?.id { Divider() }
                }
            }
        }
        .card()
    }

    private var quickActions: some View {
        VStack(spacing: 10) {
            NavigationLink { KnowledgeMapView() } label: {
                actionRow(symbol: "point.3.filled.connected.trianglepath.dotted", title: "Knowledge map", subtitle: "What you've covered and what it rests on")
            }
            .buttonStyle(.plain)

            Button { sheet = .quiz } label: {
                actionRow(symbol: "questionmark.circle", title: "Quiz me", subtitle: "Questions from your own lectures")
            }
            .buttonStyle(.plain)

            NavigationLink { TutorView(conceptID: nil) } label: {
                actionRow(symbol: "person.fill.questionmark", title: "Tutor", subtitle: "Work through something properly")
            }
            .buttonStyle(.plain)

            NavigationLink { InsightsView() } label: {
                actionRow(symbol: "chart.line.uptrend.xyaxis", title: "Insights", subtitle: "What the app has learned about you")
            }
            .buttonStyle(.plain)
        }
    }

    private func actionRow(symbol: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.title3).frame(width: 30).foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.medium))
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .card()
    }
}
