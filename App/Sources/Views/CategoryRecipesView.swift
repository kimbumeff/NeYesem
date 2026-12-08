import NeYesemCore
import SwiftUI

/// All safe recipes of one category, opened from the Home category chips.
/// Cookable first, then by how little is missing, then by time.
struct CategoryRecipesView: View {
    @Environment(KitchenStore.self) private var store
    let category: RecipeCategory

    private var matches: [RecipeMatch] {
        store.safeMatches
            .filter { $0.recipe.category == category }
            .sorted(by: RecipeOrdering.byAvailability)
    }

    var body: some View {
        let matches = self.matches
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                banner(count: matches.count)
                if matches.isEmpty {
                    EmptyStateView(
                        symbol: category.symbolName,
                        title: String(localized: "Bu kategoride tarif yok"),
                        message: String(localized: "Alerjilerine ya da tercihlerine uyan bir tarif bulamadık."),
                        tint: category.tint
                    )
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(matches.enumerated()), id: \.element.id) { index, match in
                            NavigationLink(value: match.recipe) {
                                RecipeRow(match: match)
                                    .padding(.horizontal, 12)
                                    .cardSurface()
                            }
                            .buttonStyle(PressableCardStyle())
                            .staggeredAppear(index)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(category.displayName.localizedKey)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func banner(count: Int) -> some View {
        HStack(spacing: 16) {
            Text(category.emoji)
                .font(.system(size: 44))
                .frame(width: 76, height: 76)
                .background(Color.white.opacity(0.25), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(category.displayName.localizedKey)
                    .font(.display(28))
                    .foregroundStyle(Color.white)
                Text("\(count) tarif")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.9))
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(category.gradient, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .softShadow()
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }
}

/// Shared sort orders for recipe lists.
enum RecipeOrdering {
    private static let turkish = Locale(identifier: "tr_TR")

    static func byTitle(_ lhs: RecipeMatch, _ rhs: RecipeMatch) -> Bool {
        lhs.recipe.title.compare(rhs.recipe.title, locale: turkish) == .orderedAscending
    }

    /// Fewest missing first, then quickest, then alphabetical.
    static func byAvailability(_ lhs: RecipeMatch, _ rhs: RecipeMatch) -> Bool {
        if lhs.missingCount != rhs.missingCount { return lhs.missingCount < rhs.missingCount }
        if lhs.recipe.cookingTimeMinutes != rhs.recipe.cookingTimeMinutes {
            return lhs.recipe.cookingTimeMinutes < rhs.recipe.cookingTimeMinutes
        }
        return byTitle(lhs, rhs)
    }

    /// Best share of owned ingredients first, then quickest.
    static func byScore(_ lhs: RecipeMatch, _ rhs: RecipeMatch) -> Bool {
        if lhs.score != rhs.score { return lhs.score > rhs.score }
        if lhs.recipe.cookingTimeMinutes != rhs.recipe.cookingTimeMinutes {
            return lhs.recipe.cookingTimeMinutes < rhs.recipe.cookingTimeMinutes
        }
        return byTitle(lhs, rhs)
    }
}
