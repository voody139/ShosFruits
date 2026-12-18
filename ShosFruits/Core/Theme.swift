import SwiftUI

/// Design tokens.
///
/// Nothing here invents a colour: on iPhone this resolves to the system
/// dynamic palette, which is what makes the app look like it belongs on the
/// device instead of looking like a website in a shell.
enum Theme {
    // MARK: Semantic colour tokens

    /// Primary text. `Label` is dynamic and flips correctly with dark mode.
    static let textPrimary = Color.primary

    /// Secondary text, e.g. footnotes, captions.
    static let textSecondary = Color.secondary

    /// Tertiary text — hints, disabled states.
    static let textTertiary = Color(uiColor: .tertiaryLabel)

    /// Grouped-list background. Inset-grouped tables in the system apps sit on
    /// this exact colour.
    static let background = Color(uiColor: .systemGroupedBackground)
    static let backgroundSecondary = Color(uiColor: .secondarySystemGroupedBackground)

    /// Accent. Resolved by the user's theme setting, so it follows the app and
    /// never fights the system tint. Main-actor isolated because AppModel is.
    @MainActor
    static var accent: Color {
        AppModel.shared?.settings.accent.color ?? .blue
    }

    static let danger = Color(uiColor: .systemRed)
    static let warning = Color(uiColor: .systemOrange)
    static let success = Color(uiColor: .systemGreen)
    static let cyan = Color(uiColor: .systemTeal)

    // MARK: Spacing

    static let space1: CGFloat = 4
    static let space2: CGFloat = 8
    static let space3: CGFloat = 12
    static let space4: CGFloat = 20

    // MARK: Type

    /// Display numerals for gauges. Monospaced digits keep the layout steady
    /// while the value changes, which is the behaviour the system Clock uses.
    static func display(_ size: CGFloat = 28) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    static func mono(_ size: CGFloat = 12, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// Base body style: nothing exotic, just the system font at the system size.
    static let body = Font.body
}

// MARK: - Reusable rows

/// A row whose value uses tabular numbers, so 62 % → 63 % does not shift the
/// rest of the row.
struct StatRow: View {
    var label: String
    var value: String
    var tint: Color = .primary

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.body.monospacedDigit())
                .foregroundStyle(tint)
                .multilineTextAlignment(.trailing)
        }
    }
}

/// A small rounded label used for status, e.g. "Nominal", "Needs entitlement".
struct Pill: View {
    var text: String
    var tint: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
    }
}

/// Horizontal meter.
struct MetricBar: View {
    var fraction: Double
    var tint: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(tint)
                    .frame(width: max(3, geo.size.width * min(max(fraction, 0), 1)))
            }
        }
        .frame(height: 6)
    }
}

/// The honesty footer. Respects the Settings toggle.
struct Disclaimer: View {
    @Environment(AppModel.self) private var app
    var text: String

    var body: some View {
        if app.settings.showCapabilityFooters {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Text(text)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The standard screen wrapper. Every tab uses this so title placement and
/// scroll behaviour are identical app-wide.
struct StudioScreen<Content: View>: View {
    var title: String
    var subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space3) {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                content
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .scrollIndicators(.hidden)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
    }
}

/// A row inside a `List` that opens a destination. Uses the system chevron,
/// so it is instantly recognisable.
struct NavigateRow<Label: View, Destination: View>: View {
    var destination: Destination
    @ViewBuilder var label: () -> Label

    var body: some View {
        NavigationLink(destination: destination, label: label)
    }
}
