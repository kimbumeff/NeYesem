import NeYesemCore
import SwiftUI

/// Freshness word next to a pantry item: "3 gün kaldı", "Yarın", "Bugün", "Geçti".
/// Plain `footnote` text in `mustard` / `accent` (no pill); the word is always there, so colour is
/// never the only signal (docs/design/screens/pantry.md ⑤).
struct FreshnessBadge: View {
    let daysLeft: Int

    private var freshness: Freshness { ShelfLife.freshness(daysLeft: daysLeft) }

    var body: some View {
        Text(ShelfLife.localizedBadgeText(daysLeft: daysLeft))
            .typeStyle(.footnote)
            .monospacedDigit()
            .foregroundStyle(freshness.badgeTint)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Left column of a "price card" pantry row (pantry.md ②): a big condensed numeral with its unit
/// word ("2" / "gün"), or just the word ("yarın", "bugün", "geçti"). Decorative for VoiceOver:
/// the row's label carries the freshness word.
struct FreshnessColumn: View {
    let daysLeft: Int?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title2) private var columnWidth: CGFloat = 64

    init(daysLeft: Int?) {
        self.daysLeft = daysLeft
    }

    var body: some View {
        content
            .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : columnWidth, alignment: .leading)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        if let daysLeft {
            let parts = ShelfLife.columnText(daysLeft: daysLeft)
            let tint = ShelfLife.freshness(daysLeft: daysLeft).columnTint
            if let numeral = parts.numeral {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: numeral)
                        .typeStyle(.numeralL)
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(verbatim: parts.word)
                        .typeStyle(.meta)
                        .foregroundStyle(tint)
                }
            } else {
                Text(verbatim: parts.word)
                    .typeStyle(.title2)
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        } else {
            Color.clear.frame(height: 1)
        }
    }
}

extension ShelfLife {
    /// `badgeText(daysLeft:)` from the catalog: NeYesemCore has no resources and stays Turkish,
    /// so the same Turkish texts are the catalog keys here.
    static func localizedBadgeText(daysLeft: Int) -> String {
        if daysLeft < 0 { return String(appLocalized: "Geçti") }
        if daysLeft == 0 { return String(appLocalized: "Bugün") }
        if daysLeft == 1 { return String(appLocalized: "Yarın") }
        return String(appLocalized: "\(daysLeft) gün kaldı")
    }

    /// Parts of the price-card column: `("2", "gün")`, or `(nil, "yarın")` for single words.
    static func columnText(daysLeft: Int) -> (numeral: String?, word: String) {
        if daysLeft < 0 { return (nil, String(appLocalized: "geçti")) }
        if daysLeft == 0 { return (nil, String(appLocalized: "bugün")) }
        if daysLeft == 1 { return (nil, String(appLocalized: "yarın")) }
        return ("\(daysLeft)", String(appLocalized: "gün"))
    }
}

extension Freshness {
    /// Small freshness text: `mustard` while it is still good, `accent` from the last day on.
    var badgeTint: Color {
        switch self {
        case .taze: return .mustard
        case .yakinda: return .mustard
        case .bugun: return .accent
        case .gecti: return .accent
        }
    }

    /// Big column numeral: urgent days in `mustard`/`accent`, later dates in `ink` (expiry sort).
    var columnTint: Color {
        switch self {
        case .taze: return .ink
        case .yakinda: return .mustard
        case .bugun: return .accent
        case .gecti: return .accent
        }
    }
}

extension StorageLocation {
    var storageSymbol: String {
        switch self {
        case .dolap: return "cabinet"
        case .buzdolabi: return "refrigerator"
        case .dondurucu: return "snowflake"
        }
    }
}
