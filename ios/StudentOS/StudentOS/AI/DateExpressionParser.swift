import Foundation

/// Understands the date/time language students actually use: "friday at 4",
/// "tomorrow evening", "next thursday", "7-11", "in 2 hours".
struct DateExpressionParser {
    let clock: AppClock

    /// Returns candidate windows, best guess first. A window with zero duration
    /// means "a point in time" — the caller decides how long it lasts.
    func parse(_ text: String, now: Date) -> [TimeWindow] {
        let lower = text.lowercased()
        var results: [TimeWindow] = []

        // Explicit ranges first: "7-11", "from 2 to 4", "9:30 to 11".
        if let range = parseRange(lower, baseDay: resolveDay(lower, now: now) ?? clock.startOfDay(now), now: now) {
            results.append(range)
        }

        // A day plus a time.
        let day = resolveDay(lower, now: now)
        if let minutes = parseTimeOfDay(lower) {
            let base = day ?? clock.startOfDay(now)
            var start = clock.date(onDayOf: base, minutesSinceMidnight: minutes)
            // "at 4" when it's already 6pm and no day was given means tomorrow.
            if day == nil && start < now {
                start = clock.adding(days: 1, to: start)
            }
            results.append(TimeWindow(start: start, end: start))
        } else if let day {
            // A bare day: use a sensible part-of-day anchor.
            let anchor = partOfDayMinute(lower) ?? 9 * 60
            let start = clock.date(onDayOf: day, minutesSinceMidnight: anchor)
            results.append(TimeWindow(start: start, end: start))
        }

        // Relative offsets: "in 2 hours", "in 20 minutes".
        if let offset = parseRelativeOffset(lower) {
            let start = now.addingTimeInterval(TimeInterval(offset) * 60)
            results.append(TimeWindow(start: start, end: start))
        }

        // Fall back to the system data detector for anything exotic.
        if results.isEmpty {
            if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) {
                let range = NSRange(text.startIndex..., in: text)
                for match in detector.matches(in: text, range: range) {
                    guard let date = match.date else { continue }
                    let duration = match.duration
                    results.append(TimeWindow(start: date, end: date.addingTimeInterval(duration)))
                }
            }
        }

        return results
    }

    // MARK: - Days

    private func resolveDay(_ text: String, now: Date) -> Date? {
        if text.contains("today") || text.contains("tonight") || text.contains("this evening") || text.contains("this afternoon") || text.contains("this morning") {
            return clock.startOfDay(now)
        }
        if text.contains("tomorrow") { return clock.adding(days: 1, to: clock.startOfDay(now)) }
        if text.contains("day after tomorrow") { return clock.adding(days: 2, to: clock.startOfDay(now)) }
        if text.contains("yesterday") { return clock.adding(days: -1, to: clock.startOfDay(now)) }

        let names = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
        for (index, name) in names.enumerated() {
            guard text.contains(name) || text.contains(String(name.prefix(3)) + " ") else { continue }
            let target = index + 1 // ISO weekday
            let current = clock.weekday(now)
            var delta = target - current
            if delta <= 0 { delta += 7 }
            if text.contains("next ") { delta += 7 }
            if text.contains("this ") && delta >= 7 { delta -= 7 }
            return clock.adding(days: delta, to: clock.startOfDay(now))
        }

        // "in 3 days", "in a week".
        if text.contains("in a week") || text.contains("next week") {
            return clock.adding(days: 7, to: clock.startOfDay(now))
        }
        if let regex = try? NSRegularExpression(pattern: "in\\s+([0-9]+)\\s+days?"),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let range = Range(match.range(at: 1), in: text),
           let days = Int(text[range]) {
            return clock.adding(days: days, to: clock.startOfDay(now))
        }

        // Explicit dates: "4 september", "september 4", "4/9".
        if let date = parseExplicitDate(text, now: now) { return date }

        return nil
    }

    private func parseExplicitDate(_ text: String, now: Date) -> Date? {
        let months = ["january", "february", "march", "april", "may", "june", "july",
                      "august", "september", "october", "november", "december"]
        for (index, month) in months.enumerated() {
            let short = String(month.prefix(3))
            guard text.contains(month) || text.contains(short) else { continue }
            let pattern = "([0-9]{1,2})(?:st|nd|rd|th)?\\s+(?:of\\s+)?\(short)|\(short)[a-z]*\\s+([0-9]{1,2})(?:st|nd|rd|th)?"
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { continue }
            var day: Int?
            for group in 1...2 {
                if let range = Range(match.range(at: group), in: text) { day = Int(text[range]) }
                if day != nil { break }
            }
            guard let day else { continue }
            var components = clock.calendar.dateComponents([.year], from: now)
            components.month = index + 1
            components.day = day
            components.hour = 9
            guard var date = clock.calendar.date(from: components) else { continue }
            if date < clock.startOfDay(now) {
                components.year = (components.year ?? 2024) + 1
                date = clock.calendar.date(from: components) ?? date
            }
            return clock.startOfDay(date)
        }
        return nil
    }

    // MARK: - Times

    /// "4", "4pm", "16:30", "half four" (not supported — deliberately).
    func parseTimeOfDay(_ text: String) -> Int? {
        let pattern = "\\b([0-9]{1,2})(?::([0-9]{2}))?\\s*(am|pm)?\\b"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, range: range)

        for match in matches {
            guard let hourRange = Range(match.range(at: 1), in: text), let rawHour = Int(text[hourRange]) else { continue }
            let minute = Range(match.range(at: 2), in: text).flatMap { Int(text[$0]) } ?? 0
            let meridiem = Range(match.range(at: 3), in: text).map { String(text[$0]) }

            // Reject things that are clearly durations or dates, not times.
            let matchStart = match.range.location
            let prefix = (text as NSString).substring(to: matchStart).lowercased()
            if prefix.hasSuffix("in ") && meridiem == nil { continue }
            if rawHour > 24 { continue }

            var hour = rawHour
            if let meridiem {
                if meridiem == "pm" && hour < 12 { hour += 12 }
                if meridiem == "am" && hour == 12 { hour = 0 }
            } else {
                // Bare numbers: assume waking hours. "at 4" means 16:00.
                if hour <= 7 { hour += 12 }
                if text.contains("morning") && hour >= 13 { hour -= 12 }
                if (text.contains("evening") || text.contains("tonight")) && hour < 12 { hour += 12 }
            }
            guard hour < 24, minute < 60 else { continue }
            return hour * 60 + minute
        }
        return nil
    }

    private func partOfDayMinute(_ text: String) -> Int? {
        if text.contains("morning") { return 9 * 60 }
        if text.contains("lunchtime") || text.contains("midday") || text.contains("noon") { return 12 * 60 }
        if text.contains("afternoon") { return 14 * 60 }
        if text.contains("evening") || text.contains("tonight") { return 19 * 60 }
        if text.contains("night") { return 21 * 60 }
        return nil
    }

    /// "7-11", "from 2 to 4", "between 9 and 11".
    private func parseRange(_ text: String, baseDay: Date, now: Date) -> TimeWindow? {
        let patterns = [
            "([0-9]{1,2})(?::([0-9]{2}))?\\s*(am|pm)?\\s*(?:-|–|—|to|until|till)\\s*([0-9]{1,2})(?::([0-9]{2}))?\\s*(am|pm)?",
            "between\\s+([0-9]{1,2})(?::([0-9]{2}))?\\s*(am|pm)?\\s+and\\s+([0-9]{1,2})(?::([0-9]{2}))?\\s*(am|pm)?"
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { continue }

            func value(_ hourGroup: Int, _ minuteGroup: Int, _ meridiemGroup: Int) -> Int? {
                guard let hourRange = Range(match.range(at: hourGroup), in: text), let raw = Int(text[hourRange]) else { return nil }
                let minute = Range(match.range(at: minuteGroup), in: text).flatMap { Int(text[$0]) } ?? 0
                let meridiem = Range(match.range(at: meridiemGroup), in: text).map { String(text[$0]) }
                var hour = raw
                if let meridiem {
                    if meridiem == "pm" && hour < 12 { hour += 12 }
                    if meridiem == "am" && hour == 12 { hour = 0 }
                } else if hour <= 7 {
                    hour += 12
                }
                guard hour < 24, minute < 60 else { return nil }
                return hour * 60 + minute
            }

            guard var startMinute = value(1, 2, 3), var endMinute = value(4, 5, 6) else { continue }
            // "7-11" in the evening: if the end is before the start, it crossed noon or midnight.
            if endMinute <= startMinute {
                if endMinute + 12 * 60 > startMinute && endMinute + 12 * 60 < 24 * 60 {
                    endMinute += 12 * 60
                } else {
                    endMinute += 24 * 60
                }
            }
            if startMinute >= 24 * 60 { startMinute -= 24 * 60 }
            let start = clock.date(onDayOf: baseDay, minutesSinceMidnight: startMinute)
            let end = start.addingTimeInterval(TimeInterval(endMinute - startMinute) * 60)
            guard end > start else { continue }
            return TimeWindow(start: start, end: end)
        }
        return nil
    }

    private func parseRelativeOffset(_ text: String) -> Int? {
        guard text.contains("in ") else { return nil }
        let patterns: [(String, Int)] = [("hours?", 60), ("minutes?", 1), ("mins?", 1)]
        for (unit, multiplier) in patterns {
            let pattern = "in\\s+(?:an?\\s+)?([0-9]*)\\s*\(unit)"
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { continue }
            let raw = Range(match.range(at: 1), in: text).flatMap { Int(text[$0]) } ?? 1
            return raw * multiplier
        }
        return nil
    }
}
