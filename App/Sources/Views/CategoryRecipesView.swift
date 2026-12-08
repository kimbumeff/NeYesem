import NeYesemCore
import SwiftUI

/// All safe recipes of one category, opened from the Home contents list.
/// Cookable first, then by how little is missing, then by time. Ruled rows, no cards.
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
            VStack(alignment: .leading, spacing: Space.s4) {
                header(count: matches.count)
                if matches.isEmpty {
                    RecipeEmptyBlock(
                        title: String(localized: "Bu kategoride tarif yok"),
                        message: String(localized: "Alerjilerine ya da tercihlerine uyan bir tarif bulamadık.")
                    )
                } else {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(matches) { match in
                            NavigationLink(value: match.recipe) {
                                RuledRecipeRow(match: match, detail: .missingCount)
                            }
                            .buttonStyle(PressableRowStyle())
                            Rule(.hair)
                        }
                    }
                }
            }
            .screenMargin()
            .padding(.bottom, Space.s8)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(category.displayName.localizedKey)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Category name in Archivo with its 2pt print-tone rule, then "{n} tarif".
    private func header(count: Int) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            SectionHeader(category.displayName.localizedKey, variant: .category(category.tint))
            Text("\(count) tarif")
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
        }
        .padding(.top, Space.s4)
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
