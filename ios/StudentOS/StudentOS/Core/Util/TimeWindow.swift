import Foundation

/// A half-open interval of wall-clock time: `[start, end)`.
///
/// Every planning decision in StudentOS is ultimately "which item goes into
/// which window", so this type is deliberately tiny and value-semantic.
struct TimeWindow: Codable, Hashable, Identifiable {
    var start: Date
    var end: Date

    var id: String { "\(start.timeIntervalSince1970)-\(end.timeIntervalSince1970)" }

    init(start: Date, end: Date) {
        self.start = start
        self.end = max(start, end)
    }

    init(start: Date, minutes: Int) {
        self.init(start: start, end: start.addingTimeInterval(TimeInterval(minutes) * 60))
    }

    var duration: TimeInterval { end.timeIntervalSince(start) }
    var minutes: Int { Int((duration / 60).rounded(.down)) }
    var isEmpty: Bool { duration <= 0 }
    var midpoint: Date { start.addingTimeInterval(duration / 2) }

    func contains(_ date: Date) -> Bool { date >= start && date < end }

    func overlaps(_ other: TimeWindow) -> Bool {
        start < other.end && other.start < end
    }

    func intersection(_ other: TimeWindow) -> TimeWindow? {
        let s = max(start, other.start)
        let e = min(end, other.end)
        guard e > s else { return nil }
        return TimeWindow(start: s, end: e)
    }

    /// Removes `other` from the receiver, returning 0, 1 or 2 remaining pieces.
    func subtracting(_ other: TimeWindow) -> [TimeWindow] {
        guard overlaps(other) else { return [self] }
        var pieces: [TimeWindow] = []
        if other.start > start { pieces.append(TimeWindow(start: start, end: other.start)) }
        if other.end < end { pieces.append(TimeWindow(start: other.end, end: end)) }
        return pieces.filter { !$0.isEmpty }
    }

    func clamped(to bounds: TimeWindow) -> TimeWindow? { intersection(bounds) }

    /// Splits the window into consecutive chunks of at most `maxMinutes`,
    /// discarding any trailing remainder shorter than `minMinutes`.
    func chunks(maxMinutes: Int, minMinutes: Int) -> [TimeWindow] {
        guard maxMinutes > 0 else { return [] }
        var result: [TimeWindow] = []
        var cursor = start
        while cursor < end {
            let remaining = Int(end.timeIntervalSince(cursor) / 60)
            let take = min(maxMinutes, remaining)
            if take < minMinutes { break }
            let next = cursor.addingTimeInterval(TimeInterval(take) * 60)
            result.append(TimeWindow(start: cursor, end: next))
            cursor = next
        }
        return result
    }
}

extension Array where Element == TimeWindow {
    /// Merges overlapping / touching windows into a normalised, sorted set.
    func normalised() -> [TimeWindow] {
        let sorted = self.filter { !$0.isEmpty }.sorted { $0.start < $1.start }
        var out: [TimeWindow] = []
        for w in sorted {
            if let last = out.last, w.start <= last.end {
                out[out.count - 1] = TimeWindow(start: last.start, end: Swift.max(last.end, w.end))
            } else {
                out.append(w)
            }
        }
        return out
    }

    /// Subtracts a set of busy windows from the receiver.
    func subtracting(_ others: [TimeWindow]) -> [TimeWindow] {
        var current = self.normalised()
        for other in others.normalised() {
            current = current.flatMap { $0.subtracting(other) }
        }
        return current.filter { !$0.isEmpty }
    }

    var totalMinutes: Int { reduce(0) { $0 + $1.minutes } }
}
