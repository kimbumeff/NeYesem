import NeYesemCore
import SwiftUI

/// v3 cover scene for a recipe group (category, collection): up to three of its dishes as
/// overlapping cut-outs, the middle one larger, the outer ones slightly turned. Decorative.
/// Draws nothing when none of the recipes has artwork.
struct PlateCollage: View {
    private let recipes: [Recipe]

    @ScaledMetric(relativeTo: .title) private var height: CGFloat = 150

    private static let maxPlates = 3
    private static let sideScale: CGFloat = 0.78
    private static let sideTurn: Double = 8

    /// Explicit: the private `@ScaledMetric` would make the memberwise init private.
    init(recipes: [Recipe]) {
        self.recipes = Array(
            recipes.filter { Illustration.recipe($0) != nil }.prefix(Self.maxPlates)
        )
    }

    var body: some View {
        if !recipes.isEmpty {
            HStack(spacing: -height * 0.18) {
                ForEach(Array(arranged.enumerated()), id: \.offset) { index, recipe in
                    let isCentre = index == arranged.count / 2 && arranged.count > 1
                    PlateImage(recipe: recipe, size: .hero)
                        .frame(width: height, height: height)
                        .scaleEffect(isCentre || arranged.count == 1 ? 1 : Self.sideScale)
                        .rotationEffect(.degrees(turn(for: index)))
                        .zIndex(isCentre ? 1 : 0)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .accessibilityHidden(true)
        }
    }

    /// The strongest dish in the middle: [2nd, 1st, 3rd].
    private var arranged: [Recipe] {
        guard recipes.count == Self.maxPlates else { return recipes }
        return [recipes[1], recipes[0], recipes[2]]
    }

    private func turn(for index: Int) -> Double {
        guard arranged.count > 1 else { return 0 }
        if index == 0 { return -Self.sideTurn }
        if index == arranged.count - 1, index != arranged.count / 2 { return Self.sideTurn }
        return 0
    }
}
