import SwiftUI

/// v3 empty-state picture (SYSTEM.md §v3): a small still life of ingredient cut-outs, slightly
/// turned and overlapping, instead of the empty placeholder plate. Decorative.
struct EmptyStill: View {
    /// Pantry-ish defaults; screens pass their own trio (shopping: ekmek, süt, limon …).
    static let pantry = ["domates", "yumurta", "sogan"]
    static let shopping = ["ekmek", "sut", "limon"]
    static let recipes = ["patates", "havuc", "maydanoz"]

    private let ingredients: [String]

    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 72

    private static let turns: [Double] = [-10, 4, 12]
    private static let lifts: [CGFloat] = [0, -0.12, 0.04]

    /// Explicit: the private `@ScaledMetric` would make the memberwise init private.
    init(_ ingredients: [String] = EmptyStill.pantry) {
        self.ingredients = Array(ingredients.prefix(Self.turns.count))
    }

    var body: some View {
        HStack(spacing: -size * 0.22) {
            ForEach(Array(ingredients.enumerated()), id: \.offset) { index, name in
                PlateImage(ingredient: name, size: .hero)
                    .frame(width: size, height: size)
                    .rotationEffect(.degrees(Self.turns[index]))
                    .offset(y: size * Self.lifts[index])
            }
        }
        .padding(.vertical, Space.s2)
        .accessibilityHidden(true)
    }
}
