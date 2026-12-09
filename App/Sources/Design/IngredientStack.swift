import NeYesemCore
import SwiftUI

/// v3 signature (SYSTEM.md §v3): the dish's owned ingredients as small overlapping cut-outs, then
/// a tomato "+N" capsule for the missing ones, or "Hepsi var" in olive. With nothing owned to show
/// it stays out of the way (the fact line already says "N malzeme eksik").
/// Decorative except the status word; the row around it carries the full spoken label.
struct IngredientStack: View {
    let match: RecipeMatch

    static let maxShown = 4
    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 24

    /// Explicit: the private `@ScaledMetric` would make the memberwise init private.
    init(match: RecipeMatch) {
        self.match = match
    }

    var body: some View {
        if !shownOwned.isEmpty || match.missing.isEmpty {
            HStack(spacing: Space.s2) {
                HStack(spacing: -size * 0.25) {
                    ForEach(Array(shownOwned.enumerated()), id: \.offset) { _, name in
                        PlateImage(ingredient: name, size: .hero)
                            .frame(width: size, height: size)
                    }
                    if !match.missing.isEmpty {
                        Text(verbatim: "+\(match.missing.count)")
                            .font(.system(size: size * 0.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(Color.accent)
                            .padding(.horizontal, size * 0.25)
                            .frame(minWidth: size, minHeight: size)
                            .background(Color.accent.opacity(0.14), in: Capsule())
                    }
                }
                .accessibilityHidden(true)
                if match.missing.isEmpty {
                    Text("Hepsi var")
                        .typeStyle(.footnote)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.olive)
                }
            }
        }
    }

    /// Owned ingredients that have artwork, in recipe order.
    private var shownOwned: [String] {
        Array(match.owned.map(\.name).filter { Illustration.ingredient($0) != nil }.prefix(Self.maxShown))
    }
}
