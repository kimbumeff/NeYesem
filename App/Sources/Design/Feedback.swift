import SwiftUI

/// Loading line (docs/design/SYSTEM.md §5.14, replaces `FoodHopAnimation`): system spinner in
/// `ink` + kicker-style text ("BAKIYORUM…" by default), left-aligned.
struct LoadingLine: View {
    /// Localized text; the kicker uppercases it.
    var text: String = String(appLocalized: "Bakıyorum…")

    var body: some View {
        HStack(spacing: Space.s2) {
            ProgressView()
                .tint(Color.ink)
            Kicker(text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Static skeleton placeholder (replaces `shimmering`): a `raised` block the size of the text line
/// it stands for, square, no animation. Only where a load over 300 ms is expected.
struct SkeletonBlock: View {
    var width: CGFloat? = nil
    var height: CGFloat = Space.s4

    var body: some View {
        Rectangle()
            .fill(Color.raised)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .accessibilityHidden(true)
    }
}

/// Shopping/filter checkbox (SYSTEM.md §5.4 ShoppingRow): 24pt circle, unchecked 1.5pt
/// `ruleStrong` ring, checked `ink` fill with an `onInk` checkmark. Decorative: the row carries the
/// VoiceOver label, the `.isButton` trait and the "alındı"/"alınmadı" value. Give the tappable row
/// (or the 44×44 button around this) the hit area.
struct CheckCircle: View {
    let isChecked: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let diameter: CGFloat = 26
    static let ringWidth: CGFloat = 1.5

    var body: some View {
        ZStack {
            if isChecked {
                Circle()
                    .fill(Color.olive)
                Image(systemName: "checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.raised)
            } else {
                Circle()
                    .strokeBorder(Color.ruleStrong, lineWidth: CheckCircle.ringWidth)
            }
        }
        .frame(width: CheckCircle.diameter, height: CheckCircle.diameter)
        .animation(Motion.state.animation(reduceMotion: reduceMotion), value: isChecked)
        .accessibilityHidden(true)
    }
}
