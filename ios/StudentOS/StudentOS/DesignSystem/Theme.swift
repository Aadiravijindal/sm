import SwiftUI

/// The app's visual language: quiet, dense with information, never shouty.
enum Theme {
    static let corner: CGFloat = 16
    static let cardCorner: CGFloat = 20
    static let spacing: CGFloat = 14

    enum Palette {
        static let accent = Color("AccentColor")

        static func demand(_ demand: EnergyDemand) -> Color {
            switch demand {
            case .deep: return Color(red: 0.36, green: 0.44, blue: 0.92)
            case .creative: return Color(red: 0.62, green: 0.38, blue: 0.86)
            case .medium: return Color(red: 0.24, green: 0.58, blue: 0.78)
            case .light: return Color(red: 0.28, green: 0.66, blue: 0.60)
            case .admin: return Color(red: 0.55, green: 0.56, blue: 0.62)
            case .physical: return Color(red: 0.90, green: 0.50, blue: 0.28)
            case .social: return Color(red: 0.88, green: 0.42, blue: 0.55)
            case .rest: return Color(red: 0.45, green: 0.52, blue: 0.60)
            }
        }

        static func risk(_ level: RiskLevel) -> Color {
            switch level {
            case .none: return Color(red: 0.30, green: 0.68, blue: 0.44)
            case .low: return Color(red: 0.45, green: 0.66, blue: 0.40)
            case .medium: return Color(red: 0.88, green: 0.68, blue: 0.24)
            case .high: return Color(red: 0.90, green: 0.46, blue: 0.22)
            case .critical: return Color(red: 0.85, green: 0.28, blue: 0.28)
            }
        }

        static func mode(_ mode: DayMode) -> Color {
            switch mode {
            case .normal: return Color.secondary
            case .recovery: return Color(red: 0.30, green: 0.56, blue: 0.82)
            case .exhausted: return Color(red: 0.55, green: 0.45, blue: 0.78)
            case .exam: return Color(red: 0.84, green: 0.38, blue: 0.34)
            case .deadline: return Color(red: 0.90, green: 0.50, blue: 0.20)
            case .free: return Color(red: 0.28, green: 0.68, blue: 0.56)
            case .travel: return Color(red: 0.40, green: 0.60, blue: 0.70)
            }
        }

        static func course(_ hex: String) -> Color {
            Color(hex: hex) ?? accent
        }
    }
}

extension Color {
    init?(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let int = UInt32(value, radix: 16) else { return nil }
        self.init(
            .sRGB,
            red: Double((int >> 16) & 0xFF) / 255,
            green: Double((int >> 8) & 0xFF) / 255,
            blue: Double(int & 0xFF) / 255,
            opacity: 1
        )
    }

    static let cardBackground = Color(.secondarySystemGroupedBackground)
    static let screenBackground = Color(.systemGroupedBackground)
}

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: Theme.cardCorner, style: .continuous))
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardModifier(padding: padding)) }

    /// Applies a modifier only when a condition holds — keeps view code flat.
    @ViewBuilder
    func applyIf<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition { transform(self) } else { self }
    }
}
