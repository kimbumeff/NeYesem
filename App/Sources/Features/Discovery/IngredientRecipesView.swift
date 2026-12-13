import NeYesemCore
import SwiftUI

/// Recipes that use one pantry item, opened from Home's "Önce bunları kullan" shelf
/// ("Mantar · 1 gün" → every safe recipe with mantar). Cookable first, like the category pages.
struct IngredientRecipesView: View {
    @Environment(KitchenStore.self) private var store
    /// What the user calls it ("Kültür mantarı").
    let displayName: String
    /// The pantry item's canonical name ("mantar"), used for matching.
    let normalizedName: String

    private var matches: [RecipeMatch] {
        IngredientRecipeLookup.matches(
            canonical: normalizedName,
            written: displayName,
            in: store.safeMatches
        )
        .sorted(by: RecipeOrdering.byAvailability)
    }

    var body: some View {
        let matches = self.matches
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s4) {
                header(matches)
                if matches.isEmpty {
                    RecipeEmptyBlock(
                        title: String(appLocalized: "Bu malzemeyle tarif bulamadık"),
                        message: String(appLocalized: "Şef'e sorarsan elindekilerle bir fikir bulur.")
                    )
                } else {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(matches) { match in
                            // This screen is itself pushed with a destination link, so a value
                            // link here would land *under* it on the stack (SwiftUI pushes value
                            // destinations below view destinations). Push the detail directly.
                            NavigationLink {
                                RecipeDetailView(recipe: match.recipe, source: "ingredient")
                            } label: {
                                RuledRecipeRow(match: match, detail: .missingCount)
                            }
                            .buttonStyle(PressableRowStyle())
                        }
                    }
                }
            }
            .screenMargin()
            .padding(.bottom, Space.s8)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(Text(verbatim: displayName))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("ingredient_recipes")
    }

    private func header(_ matches: [RecipeMatch]) -> some View {
        HStack(alignment: .center, spacing: Space.s3) {
            PlateImage(ingredient: normalizedName, size: .m)
            VStack(alignment: .leading, spacing: Space.s1) {
                Text("\(displayName) ile yapılanlar")
                    .typeStyle(.title1)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("\(matches.count) tarif")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.top, Space.s4)
    }
}

/// Matches recipes by the pantry item's canonical name, falling back to the written name.
enum IngredientRecipeLookup {
    static func matches(canonical: String, written: String, in matches: [RecipeMatch]) -> [RecipeMatch] {
        let recipes = matches.map(\.recipe)
        var ids = Set(IngredientGuideLibrary.recipes(using: canonical, in: recipes).map(\.id))
        if ids.isEmpty {
            ids = Set(IngredientGuideLibrary.recipes(using: written, in: recipes).map(\.id))
        }
        return matches.filter { ids.contains($0.recipe.id) }
    }
}
