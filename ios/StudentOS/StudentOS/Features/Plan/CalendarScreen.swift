import SwiftUI

/// The traditional calendar. Present, correct, and deliberately not the star of
/// the show — the adaptive agenda is.
struct CalendarScreen: View {
    @EnvironmentObject private var store: AppStore
    @State private var anchor = Date()
    @State private var mode: Mode = .week

    enum Mode: String, CaseIterable, Identifiable {
        case day = "Day", week = "Week", month = "Month"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Mode", selection: $mode) {
                ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            switch mode {
            case .day: DayGrid(date: anchor)
            case .week: WeekGrid(anchor: $anchor)
            case .month: MonthGrid(anchor: $anchor, onSelect: { anchor = $0; mode = .day })
            }
        }
    }
}

/// Hour-by-hour view of one day, plan and commitments overlaid.
struct DayGrid: View {
    @EnvironmentObject private var store: AppStore
    var date: Date
    private let hourHeight: CGFloat = 56

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                ZStack(alignment: .topLeading) {
                    VStack(spacing: 0) {
                        ForEach(0..<24, id: \.self) { hour in
                            HStack(alignment: .top, spacing: 8) {
                                Text(String(format: "%02d", hour))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.tertiary)
                                    .frame(width: 26, alignment: .trailing)
                                Rectangle()
                                    .fill(Color.secondary.opacity(0.12))
                                    .frame(height: 1)
                            }
                            .frame(height: hourHeight, alignment: .top)
                            .id(hour)
                        }
                    }

                    ForEach(entries) { entry in
                        entryView(entry)
                    }

                    if store.clock.isSameDay(date, store.tick) {
                        let offset = CGFloat(store.clock.minutesSinceMidnight(store.tick)) / 60 * hourHeight
                        HStack(spacing: 0) {
                            Circle().fill(Color.red).frame(width: 6, height: 6)
                            Rectangle().fill(Color.red).frame(height: 1)
                        }
                        .padding(.leading, 34)
                        .offset(y: offset)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 60)
            }
            .onAppear {
                proxy.scrollTo(max(0, store.clock.calendar.component(.hour, from: store.tick) - 2), anchor: .top)
            }
        }
    }

    private struct Entry: Identifiable {
        var id: UUID
        var title: String
        var window: TimeWindow
        var color: Color
        var isFixed: Bool
    }

    private var entries: [Entry] {
        var out: [Entry] = store.snapshot.events(on: date, clock: store.clock).map {
            Entry(
                id: $0.id,
                title: $0.title,
                window: $0.window,
                color: $0.isCancelled ? .gray : Theme.Palette.demand($0.constraints.demand),
                isFixed: $0.constraints.flexibility == .fixed
            )
        }
        let planned = store.snapshot.plan(for: date, clock: store.clock)?.blocks ?? []
        out.append(contentsOf: planned.filter { $0.eventID == nil }.map {
            Entry(id: $0.id, title: $0.title, window: $0.window, color: Theme.Palette.demand($0.demand), isFixed: false)
        })
        return out
    }

    private func entryView(_ entry: Entry) -> some View {
        let startMinutes = CGFloat(store.clock.minutesSinceMidnight(entry.window.start))
        let height = max(18, CGFloat(entry.window.minutes) / 60 * hourHeight)
        return VStack(alignment: .leading, spacing: 1) {
            Text(entry.title).font(.caption.weight(.medium)).lineLimit(1)
            if height > 32 {
                Text(Format.range(entry.window, calendar: store.clock.calendar))
                    .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, minHeight: height, alignment: .topLeading)
        .background(entry.color.opacity(entry.isFixed ? 0.22 : 0.12), in: RoundedRectangle(cornerRadius: 6))
        .overlay(alignment: .leading) {
            Rectangle().fill(entry.color).frame(width: 2)
        }
        .padding(.leading, 42)
        .offset(y: startMinutes / 60 * hourHeight)
    }
}

struct WeekGrid: View {
    @EnvironmentObject private var store: AppStore
    @Binding var anchor: Date

    private var days: [Date] {
        store.clock.days(from: store.clock.startOfWeek(anchor), count: 7)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    Button { anchor = store.clock.adding(days: -7, to: anchor) } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    Text(weekLabel).font(.headline)
                    Spacer()
                    Button { anchor = store.clock.adding(days: 7, to: anchor) } label: { Image(systemName: "chevron.right") }
                }
                .padding(.horizontal, 16)

                ForEach(days, id: \.self) { day in
                    let events = store.snapshot.events(on: day, clock: store.clock)
                    let blocks = store.snapshot.plan(for: day, clock: store.clock)?.blocks.filter { $0.eventID == nil && $0.category != .buffer } ?? []
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(Format.dayLabel(day, calendar: store.clock.calendar))
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if store.clock.isSameDay(day, store.now) { Pill(text: "Today", color: .accentColor) }
                        }
                        if events.isEmpty && blocks.isEmpty {
                            Text("Clear").font(.caption).foregroundStyle(.tertiary)
                        } else {
                            ForEach(events) { event in
                                HStack(spacing: 8) {
                                    Text(Format.clock(event.window.start, calendar: store.clock.calendar))
                                        .font(.caption.monospacedDigit()).frame(width: 44, alignment: .leading)
                                    Text(event.title).font(.caption).strikethrough(event.isCancelled)
                                    Spacer()
                                    if event.constraints.flexibility == .fixed {
                                        Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.tertiary)
                                    }
                                }
                            }
                            ForEach(blocks) { block in
                                HStack(spacing: 8) {
                                    Text(Format.clock(block.window.start, calendar: store.clock.calendar))
                                        .font(.caption.monospacedDigit()).frame(width: 44, alignment: .leading)
                                    Text(block.title).font(.caption).foregroundStyle(.secondary)
                                    Spacer()
                                    Text(Format.minutes(block.minutes)).font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                    .card(padding: 12)
                    .padding(.horizontal, 16)
                }
            }
            .padding(.bottom, 40)
        }
    }

    private var weekLabel: String {
        let start = store.clock.startOfWeek(anchor)
        let end = store.clock.adding(days: 6, to: start)
        return "\(Format.dayLabel(start, calendar: store.clock.calendar)) – \(Format.dayLabel(end, calendar: store.clock.calendar))"
    }
}

struct MonthGrid: View {
    @EnvironmentObject private var store: AppStore
    @Binding var anchor: Date
    var onSelect: (Date) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    Button { anchor = shift(-1) } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    Text(monthLabel).font(.headline)
                    Spacer()
                    Button { anchor = shift(1) } label: { Image(systemName: "chevron.right") }
                }
                .padding(.horizontal, 16)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(0..<7, id: \.self) { index in
                        Text(weekdaySymbol(index)).font(.caption2).foregroundStyle(.secondary)
                    }
                    ForEach(Array(gridDays().enumerated()), id: \.offset) { _, day in
                        if let day {
                            Button { onSelect(day) } label: { dayCell(day) }
                                .buttonStyle(.plain)
                        } else {
                            Color.clear.frame(height: 52)
                        }
                    }
                }
                .padding(.horizontal, 12)
            }
            .padding(.bottom, 40)
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let load = store.snapshot.plan(for: day, clock: store.clock)?.workMinutes ?? 0
        let hasExam = store.snapshot.exams.contains { store.clock.isSameDay($0.date, day) }
        let hasDeadline = store.snapshot.workItems.contains { item in
            guard let d = item.deadline else { return false }
            return store.clock.isSameDay(d, day) && item.isOpen
        }
        return VStack(spacing: 3) {
            Text("\(store.clock.calendar.component(.day, from: day))")
                .font(.caption.monospacedDigit())
            HStack(spacing: 2) {
                if hasExam { Circle().fill(Theme.Palette.risk(.critical)).frame(width: 4, height: 4) }
                if hasDeadline { Circle().fill(Theme.Palette.risk(.high)).frame(width: 4, height: 4) }
            }
            .frame(height: 5)
            ProgressBar(value: Double(load) / 480.0, color: .accentColor, height: 3)
                .padding(.horizontal, 6)
        }
        .frame(height: 52)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(store.clock.isSameDay(day, store.now) ? Color.accentColor.opacity(0.14) : Color.cardBackground)
        )
    }

    private func gridDays() -> [Date?] {
        let calendar = store.clock.calendar
        let components = calendar.dateComponents([.year, .month], from: anchor)
        guard let first = calendar.date(from: components),
              let range = calendar.range(of: .day, in: .month, for: first) else { return [] }
        let leading = (store.clock.weekday(first) - 1)
        var days: [Date?] = Array(repeating: nil, count: leading)
        for offset in 0..<range.count {
            days.append(calendar.date(byAdding: .day, value: offset, to: first))
        }
        return days
    }

    private func shift(_ months: Int) -> Date {
        store.clock.calendar.date(byAdding: .month, value: months, to: anchor) ?? anchor
    }

    private var monthLabel: String {
        let formatter = DateFormatter()
        formatter.calendar = store.clock.calendar
        formatter.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        return formatter.string(from: anchor)
    }

    private func weekdaySymbol(_ index: Int) -> String {
        let symbols = store.clock.calendar.shortStandaloneWeekdaySymbols
        // ISO ordering: Monday first.
        return symbols[(index + 1) % 7]
    }
}
