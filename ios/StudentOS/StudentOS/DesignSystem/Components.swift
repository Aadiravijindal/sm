import SwiftUI

struct SectionHeader: View {
    var title: String
    var subtitle: String?
    var action: (() -> Void)?
    var actionLabel: String = "See all"

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let action {
                Button(actionLabel, action: action)
                    .font(.subheadline)
            }
        }
    }
}

struct Pill: View {
    var text: String
    var color: Color = .secondary
    var symbol: String?

    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.caption2) }
            Text(text).font(.caption).fontWeight(.medium)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.14), in: Capsule())
        .foregroundStyle(color)
    }
}

struct ModeBadge: View {
    var mode: DayMode
    var body: some View {
        Pill(text: mode.title, color: Theme.Palette.mode(mode), symbol: mode.symbol)
    }
}

struct RiskBadge: View {
    var level: RiskLevel
    var body: some View {
        Pill(text: level.title, color: Theme.Palette.risk(level), symbol: level >= .high ? "exclamationmark.triangle.fill" : "circle.fill")
    }
}

struct DemandBadge: View {
    var demand: EnergyDemand
    var body: some View {
        Pill(text: demand.title, color: Theme.Palette.demand(demand), symbol: demand.symbol)
    }
}

/// A horizontal bar showing planned vs completed minutes.
struct ProgressBar: View {
    var value: Double
    var color: Color = .accentColor
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.16))
                Capsule()
                    .fill(color)
                    .frame(width: max(0, min(1, value)) * geometry.size.width)
            }
        }
        .frame(height: height)
    }
}

struct EmptyStateView: View {
    var symbol: String
    var title: String
    var message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.tertiary)
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 24)
    }
}

/// The "why?" disclosure that appears under every AI decision in the app.
struct ReasoningDisclosure: View {
    var reasons: [String]
    var label: String = "Why?"
    @State private var expanded = false

    var body: some View {
        if !reasons.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    withAnimation(.snappy) { expanded.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Text(label)
                        Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.caption2)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)

                if expanded {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(reasons.enumerated()), id: \.offset) { _, reason in
                            HStack(alignment: .top, spacing: 6) {
                                Text("•").foregroundStyle(.tertiary)
                                Text(reason)
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

/// A compact 24-hour focus curve.
struct EnergyCurveView: View {
    var profile: EnergyProfile
    var highlightHour: Int?

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width / 24
            HStack(alignment: .bottom, spacing: 1) {
                ForEach(0..<24, id: \.self) { hour in
                    let value = profile.hourlyFocus[hour]
                    RoundedRectangle(cornerRadius: 2)
                        .fill(hour == highlightHour ? Color.accentColor : Color.accentColor.opacity(0.25 + value * 0.5))
                        .frame(width: max(2, width - 1), height: max(3, geometry.size.height * value))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}

struct LabelledValue: View {
    var label: String
    var value: String
    var color: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
