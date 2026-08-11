// Importers/Callers: Features/Recipes/RecipesView.swift (uses RecipeListView in filtered recipe tabs)
// Affected API: SwiftUI
// Data Schemas: Recipe, RecipeIngredient, Difficulty, Category, NutritionInfo, DietTag
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import SwiftUI

struct RecipeListView: View {
    let recipes: [Recipe]
    let title: String

    var body: some View {
        if recipes.isEmpty {
            EmptyRecipeView(title: title)
        } else {
            List(recipes) { recipe in
                NavigationLink(destination: RecipeDetailView(recipe: recipe)) {
                    RecipeRowView(recipe: recipe)
                }
                .listRowBackground(AppColor.background)
            }
            .listStyle(.plain)
        }
    }
}

struct RecipeRowView: View {
    let recipe: Recipe

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            if let imageName = recipe.imageName {
                Image(imageName)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 70, height: 70)
                    .cornerRadius(AppRadius.medium)
                    .clipped()
                    .accessibilityHidden(true)
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 28))
                    .foregroundColor(AppColor.tertiaryLabel)
                    .frame(width: 70, height: 70)
                    .background(AppColor.secondaryBackground)
                    .cornerRadius(AppRadius.medium)
            }

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text(recipe.title)
                    .font(AppFont.headline)
                    .foregroundColor(AppColor.label)
                    .lineLimit(1)
                    .accessibilityLabel("\(recipe.title)")

                HStack(spacing: AppSpacing.medium) {
                    Label("\(recipe.cookTimeMinutes) dk", systemImage: "clock")
                        .font(AppFont.caption1)
                        .foregroundColor(AppColor.secondaryLabel)

                    Label("\(recipe.servings) porsiyon", systemImage: "person.2")
                        .font(AppFont.caption1)
                        .foregroundColor(AppColor.secondaryLabel)

                    Text(recipe.difficulty.rawValue)
                        .font(AppFont.caption1)
                        .foregroundColor(getDifficultyColor(recipe.difficulty))
                        .padding(.horizontal, AppSpacing.xSmall)
                        .padding(.vertical, 2)
                        .background(getDifficultyColor(recipe.difficulty).opacity(0.1))
                        .cornerRadius(AppRadius.xxxSmall)
                }

                if !recipe.dietTags.isEmpty {
                    HStack(spacing: AppSpacing.xSmall) {
                        ForEach(recipe.dietTags.prefix(3), id: \.self) { tag in
                            Text(tag.rawValue)
                                .font(AppFont.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(getTagColor(tag).opacity(0.1))
                                .foregroundColor(getTagColor(tag))
                                .cornerRadius(AppRadius.xxxSmall)
                        }
                    }
                }

                Text(recipe.summary)
                    .font(AppFont.caption1)
                    .foregroundColor(AppColor.tertiaryLabel)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(AppFont.caption1)
                .foregroundColor(AppColor.tertiaryLabel)
        }
        .padding(.vertical, AppSpacing.xSmall)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(recipe.title), \(recipe.cookTimeMinutes) dakika, \(recipe.servings) porsiyon, \(recipe.difficulty.rawValue) zorluk")
    }

    private func getDifficultyColor(_ difficulty: Difficulty) -> Color {
        switch difficulty {
        case .easy: return AppColor.secondary
        case .medium: return AppColor.tertiary
        case .hard: return AppColor.quaternary
        }
    }

    private func getTagColor(_ tag: DietTag) -> Color {
        switch tag {
        case .vegan, .vegetarian: return AppColor.secondary
        case .glutenFree, .dairyFree, .lactoseFree: return AppColor.primary
        case .nutFree: return AppColor.tertiary
        case .lowCarb, .lowFat: return AppColor.quaternary
        case .highProtein: return AppColor.quaternary
        case .kosher, .halal: return AppColor.quaternary
        }
    }
}

struct EmptyRecipeView: View {
    let title: String

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            Image(systemName: "book.closed")
                .font(.system(size: 60))
                .foregroundColor(AppColor.secondaryLabel)

            Text("\(title) için tarif bulunamadı")
                .font(AppFont.title3)
                .foregroundColor(AppColor.label)

            Text("Filtreleri değiştirmeyi deneyin veya farklı bir kategori seçin.")
                .font(AppFont.body)
                .foregroundColor(AppColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("view_empty_recipes")
    }
}