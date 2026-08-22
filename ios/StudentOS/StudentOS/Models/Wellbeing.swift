import Foundation

/// A night of sleep, planned or actual.
struct SleepRecord: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    /// The date the *wake-up* belongs to.
    var date: Date
    var window: TimeWindow
    var minutes: Int
    var quality: Double?
    var source: String = "user"

    init(id: UUID = UUID(), date: Date, window: TimeWindow, quality: Double? = nil, source: String = "user") {
        self.id = id
        self.date = date
        self.window = window
        self.minutes = window.minutes
        self.quality = quality
        self.source = source
    }
}

/// Rolling sleep debt, treated as a first-class scheduling constraint.
struct SleepModel: Codable, Hashable {
    /// The nightly target, in minutes.
    var targetMinutes: Int = 8 * 60
    /// The absolute floor the planner will not go below without consent.
    var minimumMinutes: Int = 6 * 60
    /// Preferred bedtime / wake time, minutes since midnight.
    var preferredBedtimeMinute: Int = 23 * 60 + 30
    var preferredWakeMinute: Int = 7 * 60 + 30
    /// How many nights of debt to carry in the rolling window.
    var debtWindowNights: Int = 7

    /// Debt in minutes over the trailing window (positive == underslept).
    func debtMinutes(records: [SleepRecord], now: Date, clock: AppClock) -> Int {
        let cutoff = clock.adding(days: -debtWindowNights, to: clock.startOfDay(now))
        let recent = records.filter { $0.date >= cutoff && $0.date <= now }
        guard !recent.isEmpty else { return 0 }
        let deficit = recent.reduce(0) { $0 + (targetMinutes - $1.minutes) }
        return max(0, deficit)
    }

    /// 0...1 depletion score. Weighted toward last night, because that is what
    /// today actually feels like.
    func depletion(records: [SleepRecord], now: Date, clock: AppClock) -> Double {
        let sorted = records.sorted { $0.date > $1.date }
        guard let last = sorted.first, clock.daysBetween(last.date, now) <= 1 else { return 0.3 }
        let lastNightDeficit = Double(max(0, targetMinutes - last.minutes)) / Double(targetMinutes)
        let rolling = Double(debtMinutes(records: records, now: now, clock: clock)) / Double(targetMinutes * debtWindowNights)
        return min(1, lastNightDeficit * 0.7 + rolling * 0.3 * 3)
    }

    /// The protected sleep window for the night that follows `date`.
    func protectedWindow(after date: Date, clock: AppClock, extraMinutes: Int = 0) -> TimeWindow {
        let bedtime = clock.date(onDayOf: date, minutesSinceMidnight: preferredBedtimeMinute - extraMinutes / 2)
        let wake = clock.date(onDayOf: clock.adding(days: 1, to: date), minutesSinceMidnight: preferredWakeMinute + extraMinutes / 2)
        return TimeWindow(start: bedtime, end: wake)
    }
}

/// The user's learned focus curve across the day.
struct EnergyProfile: Codable, Hashable {
    /// 24 hourly focus values in 0...1. Index 0 == 00:00–01:00 local.
    var hourlyFocus: [Double]
    /// How many observations back each hour, for confidence weighting.
    var hourlySamples: [Int]
    var updatedAt: Date = Date()

    static let `default` = EnergyProfile(
        hourlyFocus: [
            0.05, 0.05, 0.05, 0.05, 0.05, 0.10, // 00–06
            0.35, 0.55, 0.75, 0.90, 0.92, 0.80, // 06–12
            0.60, 0.45, 0.50, 0.62, 0.70, 0.72, // 12–18
            0.68, 0.75, 0.80, 0.70, 0.45, 0.20  // 18–24
        ],
        hourlySamples: Array(repeating: 0, count: 24)
    )

    func focus(at date: Date, calendar: Calendar) -> Double {
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let a = hourlyFocus[hour % 24]
        let b = hourlyFocus[(hour + 1) % 24]
        let t = Double(minute) / 60.0
        return a + (b - a) * t
    }

    /// Average focus across a window — what the scheduler actually scores.
    func focus(over window: TimeWindow, calendar: Calendar) -> Double {
        let steps = max(1, window.minutes / 15)
        var total = 0.0
        for i in 0..<steps {
            let t = window.start.addingTimeInterval(TimeInterval(i * 15 * 60))
            total += focus(at: t, calendar: calendar)
        }
        return total / Double(steps)
    }

    /// Blends a new observation into the curve with sample-count weighting.
    mutating func observe(hour: Int, focus value: Double, weight: Double = 1) {
        let h = ((hour % 24) + 24) % 24
        let n = Double(hourlySamples[h])
        let alpha = min(0.35, max(0.05, weight / (n + 4)))
        hourlyFocus[h] = min(1, max(0, hourlyFocus[h] * (1 - alpha) + value * alpha))
        hourlySamples[h] += 1
        updatedAt = Date()
    }

    /// Contiguous stretches where focus is at or above `threshold`.
    func peakRanges(threshold: Double = 0.72) -> [MinuteRange] {
        var ranges: [MinuteRange] = []
        var startHour: Int?
        for h in 0..<24 {
            if hourlyFocus[h] >= threshold {
                if startHour == nil { startHour = h }
            } else if let s = startHour {
                ranges.append(MinuteRange(s * 60, h * 60))
                startHour = nil
            }
        }
        if let s = startHour { ranges.append(MinuteRange(s * 60, 24 * 60)) }
        return ranges
    }

    var confidence: Double {
        let total = hourlySamples.reduce(0, +)
        return min(1, Double(total) / 200.0)
    }
}

/// Per-category estimation bias, learned from plan-vs-reality.
struct EstimationModel: Codable, Hashable {
    /// category raw value -> multiplier applied to the user's estimates.
    var multipliers: [String: Double] = [:]
    var samples: [String: Int] = [:]
    var updatedAt: Date = Date()

    func multiplier(for category: EventCategory) -> Double {
        multipliers[category.rawValue] ?? 1.0
    }

    /// Confidence-weighted correction applied to a raw estimate.
    func corrected(minutes: Int, category: EventCategory) -> Int {
        let n = Double(samples[category.rawValue] ?? 0)
        let confidence = min(1, n / 8.0)
        let m = multiplier(for: category)
        let effective = 1 + (m - 1) * confidence
        return max(5, Int((Double(minutes) * effective).rounded()))
    }

    mutating func observe(category: EventCategory, estimated: Int, actual: Int) {
        guard estimated > 0, actual > 0 else { return }
        let key = category.rawValue
        let ratio = min(4.0, max(0.25, Double(actual) / Double(estimated)))
        let n = Double(samples[key] ?? 0)
        let current = multipliers[key] ?? 1.0
        let alpha = 1.0 / (n + 2.0)
        multipliers[key] = current * (1 - alpha) + ratio * alpha
        samples[key] = (samples[key] ?? 0) + 1
        updatedAt = Date()
    }

    /// A sentence for the Insights screen, or nil when there is nothing to say.
    func insight(for category: EventCategory) -> String? {
        guard (samples[category.rawValue] ?? 0) >= 4 else { return nil }
        let m = multiplier(for: category)
        let pct = Int(((m - 1) * 100).rounded())
        if pct >= 15 { return "You underestimate \(category.title.lowercased()) work by about \(pct)%." }
        if pct <= -15 { return "You overestimate \(category.title.lowercased()) work by about \(-pct)%." }
        return nil
    }
}
