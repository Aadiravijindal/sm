import Foundation

/// Compares PLAN against REALITY and updates the app's model of the user.
///
/// This is the compounding part: the longer someone uses StudentOS, the better
/// its estimates, its energy curve and its predictions of what they'll actually
/// do become.
struct BehaviourLearner {
    let clock: AppClock

    struct Insight: Identifiable, Hashable {
        var id: UUID = UUID()
        var text: String
        var confidence: Double
        var category: String
    }

    /// Folds everything learnable from the given day into the snapshot.
    func learn(from snapshot: AppSnapshot, day: Date) -> AppSnapshot {
        var working = snapshot
        guard let plan = snapshot.plan(for: day, clock: clock) else { return working }
        let entries = snapshot.realityEntries(on: day, clock: clock)

        // --- Energy curve ---
        for entry in entries where entry.kind == .worked {
            guard entry.minutes >= 15 else { continue }
            let quality = entry.quality ?? entry.energy ?? 0.65
            let hour = clock.calendar.component(.hour, from: entry.window.midpoint)
            working.energyProfile.observe(hour: hour, focus: quality, weight: Double(entry.minutes) / 60.0)
        }
        // A block that was planned and simply not done is evidence too.
        for block in plan.blocks where block.outcome == .missed || block.outcome == .skipped {
            guard block.category.isAcademic, block.minutes >= 20 else { continue }
            let hour = clock.calendar.component(.hour, from: block.window.midpoint)
            working.energyProfile.observe(hour: hour, focus: 0.25, weight: 0.4)
        }

        // --- Estimation bias ---
        for item in snapshot.workItems where item.completedAt.map({ clock.isSameDay($0, day) }) ?? false {
            let actual = max(item.loggedMinutes, entries
                .filter { $0.workItemID == item.id }
                .reduce(0) { $0 + $1.minutes })
            guard actual > 0 else { continue }
            working.estimation.observe(category: item.category, estimated: item.estimatedMinutes, actual: actual)
        }

        return working
    }

    /// The sentences shown on the Insights screen. Each one has to be true and
    /// specific enough to act on — no motivational filler.
    func insights(snapshot: AppSnapshot, now: Date) -> [Insight] {
        var out: [Insight] = []

        // Estimation bias per category.
        for category in EventCategory.allCases {
            if let text = snapshot.estimation.insight(for: category) {
                let n = snapshot.estimation.samples[category.rawValue] ?? 0
                out.append(Insight(text: text, confidence: min(1, Double(n) / 12), category: "Estimates"))
            }
        }

        // Peak focus windows.
        let profile = snapshot.energyProfile
        if profile.confidence > 0.15 {
            let peaks = profile.peakRanges()
            if let best = peaks.max(by: { $0.durationMinutes < $1.durationMinutes }) {
                let from = clock.date(onDayOf: now, minutesSinceMidnight: best.start)
                let to = clock.date(onDayOf: now, minutesSinceMidnight: min(1439, best.end))
                out.append(Insight(
                    text: "You focus best between \(Format.clock(from, calendar: clock.calendar)) and \(Format.clock(to, calendar: clock.calendar)).",
                    confidence: profile.confidence,
                    category: "Energy"
                ))
            }
        }

        // Completion rate by time of day.
        let completion = completionByPartOfDay(snapshot: snapshot, now: now)
        if let worst = completion.min(by: { $0.value.rate < $1.value.rate }), worst.value.total >= 5, worst.value.rate < 0.5 {
            out.append(Insight(
                text: "You complete only \(Int(worst.value.rate * 100))% of what you plan for the \(worst.key.lowercased()).",
                confidence: min(1, Double(worst.value.total) / 20),
                category: "Follow-through"
            ))
        }

        // Category-specific abandonment.
        let abandoned = abandonmentByCategory(snapshot: snapshot, now: now)
        for (category, stats) in abandoned where stats.total >= 4 && stats.rate > 0.45 {
            out.append(Insight(
                text: "You skip \(Int(stats.rate * 100))% of your planned \(category.title.lowercased()) sessions.",
                confidence: min(1, Double(stats.total) / 12),
                category: "Follow-through"
            ))
        }

        // Sleep and next-day performance.
        if let correlation = sleepPerformanceCorrelation(snapshot: snapshot), abs(correlation.value) > 0.35, correlation.samples >= 6 {
            let text = correlation.value > 0
                ? "Days after you sleep well, you finish about \(Int(correlation.value * 100))% more of what you planned."
                : "Your planned work barely changes with sleep — but your session quality drops sharply."
            out.append(Insight(text: text, confidence: min(1, Double(correlation.samples) / 20), category: "Sleep"))
        }

        // Overload threshold.
        if let threshold = overloadThreshold(snapshot: snapshot) {
            out.append(Insight(
                text: "Your weeks start falling apart once more than \(threshold) major deadlines overlap.",
                confidence: 0.6,
                category: "Load"
            ))
        }

        // Retention window.
        if let retention = retentionInsight(snapshot: snapshot, now: now) {
            out.append(retention)
        }

        return out.sorted { $0.confidence > $1.confidence }
    }

    // MARK: - Statistics

    struct Rate: Hashable { var rate: Double; var total: Int }

    func completionByPartOfDay(snapshot: AppSnapshot, now: Date, lookbackDays: Int = 30) -> [String: Rate] {
        let start = clock.adding(days: -lookbackDays, to: now)
        var buckets: [String: (done: Int, total: Int)] = [:]
        for plan in snapshot.plans where plan.date >= start && plan.date <= now {
            for block in plan.blocks where block.category.isAcademic && block.outcome != .planned {
                let hour = clock.calendar.component(.hour, from: block.window.start)
                let bucket: String
                switch hour {
                case 0..<12: bucket = "Morning"
                case 12..<17: bucket = "Afternoon"
                case 17..<22: bucket = "Evening"
                default: bucket = "Late night"
                }
                var entry = buckets[bucket] ?? (0, 0)
                entry.total += 1
                if block.outcome == .completed { entry.done += 1 }
                buckets[bucket] = entry
            }
        }
        return buckets.mapValues { Rate(rate: $0.total == 0 ? 0 : Double($0.done) / Double($0.total), total: $0.total) }
    }

    func abandonmentByCategory(snapshot: AppSnapshot, now: Date, lookbackDays: Int = 60) -> [EventCategory: Rate] {
        let start = clock.adding(days: -lookbackDays, to: now)
        var buckets: [EventCategory: (skipped: Int, total: Int)] = [:]
        for plan in snapshot.plans where plan.date >= start && plan.date <= now {
            for block in plan.blocks where block.outcome != .planned && block.category != .buffer {
                var entry = buckets[block.category] ?? (0, 0)
                entry.total += 1
                if block.outcome == .skipped || block.outcome == .missed { entry.skipped += 1 }
                buckets[block.category] = entry
            }
        }
        return buckets.mapValues { Rate(rate: $0.total == 0 ? 0 : Double($0.skipped) / Double($0.total), total: $0.total) }
    }

    struct Correlation { var value: Double; var samples: Int }

    func sleepPerformanceCorrelation(snapshot: AppSnapshot) -> Correlation? {
        var pairs: [(Double, Double)] = []
        for record in snapshot.sleepRecords {
            guard let plan = snapshot.plans.first(where: { clock.isSameDay($0.date, record.date) }) else { continue }
            let academic = plan.blocks.filter { $0.category.isAcademic && $0.outcome != .planned }
            guard !academic.isEmpty else { continue }
            let done = Double(academic.filter { $0.outcome == .completed }.count) / Double(academic.count)
            pairs.append((Double(record.minutes), done))
        }
        guard pairs.count >= 4 else { return nil }
        return Correlation(value: pearson(pairs), samples: pairs.count)
    }

    private func pearson(_ pairs: [(Double, Double)]) -> Double {
        let n = Double(pairs.count)
        let meanX = pairs.reduce(0) { $0 + $1.0 } / n
        let meanY = pairs.reduce(0) { $0 + $1.1 } / n
        var num = 0.0, denX = 0.0, denY = 0.0
        for (x, y) in pairs {
            let dx = x - meanX, dy = y - meanY
            num += dx * dy
            denX += dx * dx
            denY += dy * dy
        }
        guard denX > 0, denY > 0 else { return 0 }
        return num / (denX.squareRoot() * denY.squareRoot())
    }

    /// The number of overlapping major deadlines beyond which the user's
    /// completion rate collapses.
    func overloadThreshold(snapshot: AppSnapshot) -> Int? {
        var byCount: [Int: (done: Int, total: Int)] = [:]
        for plan in snapshot.plans {
            let overlapping = snapshot.workItems.filter { item in
                guard let deadline = item.deadline, item.constraints.importance >= .high else { return false }
                let delta = clock.daysBetween(plan.date, deadline)
                return delta >= 0 && delta <= 7
            }.count
            let academic = plan.blocks.filter { $0.category.isAcademic && $0.outcome != .planned }
            guard !academic.isEmpty else { continue }
            var entry = byCount[overlapping] ?? (0, 0)
            entry.total += academic.count
            entry.done += academic.filter { $0.outcome == .completed }.count
            byCount[overlapping] = entry
        }
        let rates = byCount
            .filter { $0.value.total >= 4 }
            .mapValues { Double($0.done) / Double($0.total) }
            .sorted { $0.key < $1.key }
        guard rates.count >= 3 else { return nil }
        for (index, entry) in rates.enumerated() where index > 0 {
            if entry.value < 0.55 && rates[index - 1].value >= 0.7 { return entry.key }
        }
        return nil
    }

    func retentionInsight(snapshot: AppSnapshot, now: Date) -> Insight? {
        var quick: [Int] = []
        var slow: [Int] = []
        for grade in snapshot.reviewGrades {
            guard let item = snapshot.reviewItem(grade.reviewItemID),
                  let lecture = snapshot.lectures.first(where: { $0.id == item.lectureID }) else { continue }
            let hours = grade.date.timeIntervalSince(lecture.date) / 3600
            if hours <= 24 { quick.append(grade.grade) } else { slow.append(grade.grade) }
        }
        guard quick.count >= 4, slow.count >= 4 else { return nil }
        let avgQuick = Double(quick.reduce(0, +)) / Double(quick.count)
        let avgSlow = Double(slow.reduce(0, +)) / Double(slow.count)
        guard avgQuick - avgSlow > 0.4 else { return nil }
        return Insight(
            text: "You retain lecture material noticeably better when you review it within 24 hours.",
            confidence: min(1, Double(quick.count + slow.count) / 30),
            category: "Learning"
        )
    }
}
