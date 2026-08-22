import Foundation

/// Imports a university timetable from an .ics feed or file, and turns the
/// repeating parts of it into `EventSeries` rather than thousands of one-offs.
struct TimetableImporter {
    let clock: AppClock

    struct ImportResult {
        var series: [EventSeries]
        var events: [ScheduledEvent]
        var courses: [Course]
        var warnings: [String]
    }

    func importICS(_ text: String, existingCourses: [Course]) -> ImportResult {
        var events: [ScheduledEvent] = []
        var warnings: [String] = []
        var discoveredCourses: [Course] = []

        for block in Self.split(text, component: "VEVENT") {
            let fields = Self.fields(in: block)
            guard let summary = fields["SUMMARY"]?.first,
                  let startRaw = fields.first(where: { $0.key.hasPrefix("DTSTART") })?.value.first,
                  let start = Self.parseDate(startRaw, calendar: clock.calendar) else {
                warnings.append("Skipped an entry with no usable start time.")
                continue
            }
            let endRaw = fields.first(where: { $0.key.hasPrefix("DTEND") })?.value.first
            let end = endRaw.flatMap { Self.parseDate($0, calendar: clock.calendar) } ?? start.addingTimeInterval(3600)
            let location = fields["LOCATION"]?.first
            let description = fields["DESCRIPTION"]?.first ?? ""
            let uid = fields["UID"]?.first

            let title = Self.unescape(summary)
            let category = CalendarImportService.classify(title: title, notes: description)

            // Course inference from a code like "CS2040" or "MATH-201".
            var courseID: UUID?
            if let code = Self.courseCode(in: title) {
                if let existing = (existingCourses + discoveredCourses).first(where: { $0.code.caseInsensitiveCompare(code) == .orderedSame }) {
                    courseID = existing.id
                } else {
                    let course = Course(code: code, title: Self.courseTitle(in: title) ?? code)
                    discoveredCourses.append(course)
                    courseID = course.id
                }
            }

            var constraints = ConstraintSet.fixed(demand: category.defaultDemand)
            if let location, !location.isEmpty { constraints.location = PlaceRef(name: Self.unescape(location)) }

            events.append(ScheduledEvent(
                title: title,
                notes: Self.unescape(description),
                category: category,
                window: TimeWindow(start: start, end: end),
                constraints: constraints,
                courseID: courseID,
                externalID: uid,
                sourceName: "Timetable import"
            ))
        }

        let (series, remaining) = collapseIntoSeries(events)
        if events.isEmpty { warnings.append("No events found in that file.") }
        return ImportResult(series: series, events: remaining, courses: discoveredCourses, warnings: warnings)
    }

    /// Detects weekly patterns — the same title, weekday and time three or more
    /// times — and replaces them with a single recurring series.
    func collapseIntoSeries(_ events: [ScheduledEvent]) -> ([EventSeries], [ScheduledEvent]) {
        struct Key: Hashable {
            var title: String
            var weekday: Int
            var minute: Int
            var duration: Int
        }

        var groups: [Key: [ScheduledEvent]] = [:]
        for event in events {
            let key = Key(
                title: event.title,
                weekday: clock.weekday(event.window.start),
                minute: clock.minutesSinceMidnight(event.window.start),
                duration: event.window.minutes
            )
            groups[key, default: []].append(event)
        }

        var series: [EventSeries] = []
        var leftovers: [ScheduledEvent] = []
        for (key, group) in groups {
            guard group.count >= 3, let first = group.min(by: { $0.window.start < $1.window.start }),
                  let last = group.max(by: { $0.window.start < $1.window.start }) else {
                leftovers.append(contentsOf: group)
                continue
            }
            series.append(EventSeries(
                title: key.title,
                category: first.category,
                courseID: first.courseID,
                location: first.constraints.location,
                rule: RecurrenceRule(
                    frequency: .weekly,
                    weekdays: [key.weekday],
                    startMinute: key.minute,
                    durationMinutes: key.duration,
                    startDate: clock.startOfDay(first.window.start),
                    endDate: clock.endOfDay(last.window.start)
                ),
                constraints: first.constraints
            ))
        }
        return (series, leftovers)
    }

    // MARK: - ICS parsing

    static func split(_ text: String, component: String) -> [String] {
        let unfolded = text.replacingOccurrences(of: "\r\n ", with: "")
            .replacingOccurrences(of: "\n ", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
        var blocks: [String] = []
        var current: [String] = []
        var inside = false
        for line in unfolded.components(separatedBy: "\n") {
            if line.hasPrefix("BEGIN:\(component)") { inside = true; current = []; continue }
            if line.hasPrefix("END:\(component)") { inside = false; blocks.append(current.joined(separator: "\n")); continue }
            if inside { current.append(line) }
        }
        return blocks
    }

    static func fields(in block: String) -> [String: [String]] {
        var out: [String: [String]] = [:]
        for line in block.components(separatedBy: "\n") {
            guard let separator = line.firstIndex(of: ":") else { continue }
            let key = String(line[line.startIndex..<separator])
            let value = String(line[line.index(after: separator)...])
            out[key, default: []].append(value)
        }
        return out
    }

    static func parseDate(_ raw: String, calendar: Calendar) -> Date? {
        let value = raw.trimmingCharacters(in: .whitespaces)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        if value.hasSuffix("Z") {
            formatter.timeZone = TimeZone(identifier: "UTC")
            formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        } else if value.contains("T") {
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "yyyyMMdd'T'HHmmss"
        } else {
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "yyyyMMdd"
        }
        return formatter.date(from: value)
    }

    static func unescape(_ text: String) -> String {
        text.replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\,", with: ",")
            .replacingOccurrences(of: "\\;", with: ";")
            .replacingOccurrences(of: "\\\\", with: "\\")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func courseCode(in title: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "\\b([A-Z]{2,5}[ -]?[0-9]{3,5})\\b") else { return nil }
        let range = NSRange(title.startIndex..., in: title)
        guard let match = regex.firstMatch(in: title, range: range),
              let matchRange = Range(match.range(at: 1), in: title) else { return nil }
        return String(title[matchRange]).replacingOccurrences(of: " ", with: "")
    }

    static func courseTitle(in title: String) -> String? {
        guard let code = courseCode(in: title) else { return nil }
        let cleaned = title
            .replacingOccurrences(of: code, with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: " -–—:·"))
        return cleaned.isEmpty ? nil : cleaned
    }
}
