import NeYesemCore
import SwiftUI

/// v3 signature (SYSTEM.md §v3): the dish's owned ingredients as small overlapping cut-outs, then
/// a tomato "+" disc per missing ingredient (at most one shown) or "Hepsi var" in olive.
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
        HStack(spacing: Space.s2) {
            HStack(spacing: -size * 0.25) {
                ForEach(Array(shownOwned.enumerated()), id: \.offset) { _, name in
                    PlateImage(ingredient: name, size: .hero)
                        .frame(width: size, height: size)
                }
                if !match.missing.isEmpty {
                    Text(verbatim: "+")
                        .font(.system(size: size * 0.62, weight: .bold))
                        .foregroundStyle(Color.accent)
                        .frame(width: size, height: size)
                        .background(Color.accent.opacity(0.14), in: Circle())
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

    /// Owned ingredients that have artwork, in recipe order.
    private var shownOwned: [String] {
        Array(match.owned.map(\.name).filter { Illustration.ingredient($0) != nil }.prefix(Self.maxShown))
    }
}
