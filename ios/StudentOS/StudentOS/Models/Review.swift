import Foundation

/// A spaced-repetition item bound to a concept.
///
/// Uses an SM-2 variant, but with two additions that matter for students:
/// exam proximity compresses intervals, and the scheduler — not the user —
/// decides *when in the day* the review actually happens.
struct ReviewItem: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var conceptID: UUID
    var courseID: UUID?
    var lectureID: UUID?

    var easeFactor: Double = 2.5
    var intervalDays: Double = 0
    var repetitions: Int = 0
    var dueDate: Date
    var lastReviewedAt: Date?
    var lapses: Int = 0
    var estimatedMinutes: Int = 15
    var isSuspended: Bool = false

    /// 0 = total blackout, 5 = perfect recall.
    mutating func record(grade: Int, now: Date, examProximityDays: Int?) {
        let g = min(5, max(0, grade))
        lastReviewedAt = now
        if g < 3 {
            repetitions = 0
            intervalDays = 1
            lapses += 1
            easeFactor = max(1.3, easeFactor - 0.2)
        } else {
            repetitions += 1
            switch repetitions {
            case 1: intervalDays = 1
            case 2: intervalDays = 4
            default: intervalDays = (intervalDays * easeFactor).rounded()
            }
            easeFactor = max(1.3, easeFactor + (0.1 - Double(5 - g) * (0.08 + Double(5 - g) * 0.02)))
        }

        // Exam proximity compression: no point scheduling a 30-day interval
        // when the exam is in six days.
        if let days = examProximityDays, days > 0 {
            let cap = max(1.0, Double(days) / 3.0)
            intervalDays = min(intervalDays, cap)
        }
        intervalDays = max(0.5, intervalDays)
        dueDate = now.addingTimeInterval(intervalDays * 86_400)
    }

    func isDue(now: Date) -> Bool { !isSuspended && dueDate <= now }

    /// How overdue, in days. Negative means not yet due.
    func overdueDays(now: Date) -> Double { now.timeIntervalSince(dueDate) / 86_400 }
}

struct ReviewGrade: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var reviewItemID: UUID
    var conceptID: UUID
    var grade: Int
    var date: Date
    var source: String = "self"
}
