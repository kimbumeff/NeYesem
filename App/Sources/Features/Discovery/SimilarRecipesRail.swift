import NeYesemCore
import SwiftUI

/// "Benzer tarifler" at the end of a recipe (roadmap #75): up to six safe recipes sharing its
/// main ingredients, as a horizontal rail of cut-out cards. Hidden when there are none.
struct SimilarRecipesRail: View {
    @Environment(KitchenStore.self) private var store
    let recipe: Recipe

    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 150

    /// Explicit: the private `@ScaledMetric` would make the memberwise init private.
    init(recipe: Recipe) {
        self.recipe = recipe
    }

    /// Worked out once per recipe off the main actor: scoring normalises every ingredient of the
    /// whole catalogue, too much to redo on each body pass.
    @State private var similar: [Recipe] = []

    var body: some View {
        content
            .task(id: recipe.id) {
                let base = recipe
                let candidates = store.safeMatches.map(\.recipe)
                let found = await Task.detached(priority: .utility) {
                    RecipeSimilarity.similar(to: base, in: candidates)
                }.value
                guard !Task.isCancelled else { return }
                similar = found
            }
    }

    @ViewBuilder
    private var content: some View {
        let recipes = similar
        if !recipes.isEmpty {
            VStack(alignment: .leading, spacing: Space.s3) {
                SectionHeader(String(appLocalized: "Benzer tarifler"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Space.s3) {
                        ForEach(recipes) { other in
                            NavigationLink {
                                RecipeDetailView(recipe: other, source: "similar")
                            } label: {
                                card(other)
                            }
                            .buttonStyle(PressableRowStyle())
                            .accessibilityIdentifier("similar_\(other.id)")
                        }
                    }
                    .padding(.vertical, Space.s2)
                }
                .scrollClipDisabled()
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("similar_recipes")
        }
    }

    private func card(_ other: Recipe) -> some View {
        let minutes: Int = other.cookingTimeMinutes
        return VStack(alignment: .leading, spacing: Space.s2) {
            PlateImage(recipe: other, size: .hero)
                .frame(width: cardWidth - Space.s6, height: cardWidth - Space.s6)
                .frame(maxWidth: .infinity)
            Text(verbatim: other.title)
                .typeStyle(.callout)
                .fontWeight(.semibold)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.leading)
                .lineLimit(2, reservesSpace: true)
            Text("\(minutes) dk")
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
        }
        .padding(Space.s3)
        .frame(width: cardWidth, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}
