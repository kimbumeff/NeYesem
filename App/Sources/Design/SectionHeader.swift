import SwiftUI

/// Section headings (docs/design/SYSTEM.md §5.7). The same variant may not appear twice in a row on
/// a screen. Pass already-localized strings (`String(appLocalized: "Elindekiyle")`). No SF Symbols.
struct SectionHeader: View {
    enum Variant {
        /// `Rule.section` → kicker (`inkSoft`), optional trailing count or text button. Default.
        case kicker
        /// `Rule.heavy` → `title2` Archivo, optional `meta` subtitle. Max one per screen.
        case headline
        /// "01" `numeralM` in `accent` + `rowTitle`, `Rule.hair` under (detail "Malzemeler").
        case numbered(Int)
        /// Kicker text only, no rule (inside sheets/forms).
        case inline
        /// Category name `title2` + 2pt `Rule.category` in the category tint.
        case category(Color)
    }

    let title: String
    var variant: Variant = .kicker
    var subtitle: String? = nil
    /// Trailing `numeralS` count (kicker variant).
    var count: Int? = nil
    /// Trailing text button title (kicker variant), e.g. "Hepsi".
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    init(
        _ title: String,
        variant: Variant = .kicker,
        subtitle: String? = nil,
        count: Int? = nil,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.variant = variant
        self.subtitle = subtitle
        self.count = count
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        switch variant {
        case .kicker:
            VStack(alignment: .leading, spacing: Space.s2) {
                Rule(.section)
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Kicker(title)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: Space.s2)
                    trailing
                }
            }
        case .headline:
            VStack(alignment: .leading, spacing: Space.s3) {
                Rule(.heavy)
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text(verbatim: title)
                        .typeStyle(.title2)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        Text(verbatim: subtitle)
                            .typeStyle(.meta)
                            .foregroundStyle(Color.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        case .numbered(let number):
            VStack(alignment: .leading, spacing: Space.s3) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                    Text(verbatim: number < 10 ? "0\(number)" : "\(number)")
                        .typeStyle(.numeralM)
                        .foregroundStyle(Color.accent)
                        .accessibilityHidden(true)
                    Text(verbatim: title)
                        .typeStyle(.rowTitle)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                }
                Rule(.hair)
            }
        case .inline:
            Kicker(title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        case .category(let tint):
            VStack(alignment: .leading, spacing: Space.s2) {
                Text(verbatim: title)
                    .typeStyle(.title2)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Rule(.category(tint))
            }
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if let actionTitle, let action {
            Button(actionTitle, action: action)
                .buttonStyle(TextButtonStyle())
        } else if let count {
            Text(verbatim: "\(count)")
                .typeStyle(.numeralS)
                .foregroundStyle(Color.inkSoft)
        }
    }
}

/// Home's heading (SYSTEM.md §5.3): `Rule.heavy`, a kicker row (date left, trailing control such
/// as the profile icon button right), `Space.s4`, then the screen's own masthead content (dish
/// `display` title, `MatchMark(.large)`, `PlateImage(.hero)` placed by the screen).
struct Masthead<Trailing: View, Content: View>: View {
    let kicker: String
    private let trailing: Trailing
    private let content: Content

    init(kicker: String, @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.kicker = kicker
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rule(.heavy)
            HStack(alignment: .center, spacing: Space.s2) {
                Kicker(kicker)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Space.s2)
                trailing
            }
            .frame(minHeight: Theme.minHit)
            content
                .padding(.top, Space.s4)
        }
    }
}

/// Date line of the `Masthead` kicker.
enum MastheadDate {
    /// "Salı · 8 Aralık" in the app language (the `Kicker` uppercases it to "SALI · 8 ARALIK").
    static func kicker(for date: Date) -> String {
        let locale = AppLocale.locale
        let weekday = date.formatted(Date.FormatStyle(locale: locale).weekday(.wide))
        let dayMonth = date.formatted(Date.FormatStyle(locale: locale).day().month(.wide))
        return "\(weekday) · \(dayMonth)"
    }
}
