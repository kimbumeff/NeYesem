import NeYesemCore
import SwiftUI

/// Searchable grid of illustrated ingredients with a category filter. Needs `KitchenStore` in the
/// environment (pantry badges). Push inside a NavigationStack.
struct IngredientEncyclopediaView: View {
    @Environment(KitchenStore.self) private var store
    @State private var query = ""
    @State private var category: FoodCategory?

    private static let columns = [GridItem(.adaptive(minimum: 100, maximum: 140), spacing: 12)]

    var body: some View {
        let all = KnowledgeContent.illustratedIngredients
        let categories = FoodCategory.allCases.filter { candidate in all.contains { $0.category == candidate } }
        let visible = IngredientGuideLibrary.search(query, in: all)
            .filter { category == nil || $0.category == category }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                categoryFilter(categories)
                if visible.isEmpty {
                    EmptyStateView(
                        symbol: "leaf",
                        title: String(localized: "Malzeme bulunamadı"),
                        message: String(localized: "Başka bir isim dene ya da filtreyi kaldır."),
                        tint: .olive
                    )
                } else {
                    LazyVGrid(columns: Self.columns, spacing: 14) {
                        ForEach(visible) { guide in
                            NavigationLink {
                                IngredientDetailView(guide: guide)
                            } label: {
                                IngredientTile(guide: guide, isInPantry: isInPantry(guide.name))
                            }
                            .buttonStyle(PressableCardStyle())
                            .accessibilityIdentifier("encyclopedia.\(Illustration.slug(guide.name))")
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Malzeme Ansiklopedisi")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Malzeme ara")
        .accessibilityIdentifier("knowledge.encyclopedia")
    }

    private func categoryFilter(_ categories: [FoodCategory]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: String(localized: "Tümü"), symbol: "square.grid.2x2.fill", isSelected: category == nil) {
                    category = nil
                }
                ForEach(categories, id: \.self) { item in
                    filterChip(title: item.displayName.localizedKey, symbol: item.symbolName, isSelected: category == item) {
                        category = category == item ? nil : item
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 2)
        }
        .padding(.horizontal, -20)
    }

    private func filterChip(title: String, symbol: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(isSelected ? Color.white : Color.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(isSelected ? Color.olive : Color.olive.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func isInPantry(_ name: String) -> Bool {
        store.inventory.contains { IngredientMatcher.matches(pantry: $0.normalizedName, recipe: name) }
    }
}

/// Grid tile: illustration, name and a small "dolabında" check.
struct IngredientTile: View {
    let guide: IngredientGuide
    var isInPantry = false

    var body: some View {
        VStack(spacing: 8) {
            Group {
                if let art = Illustration.ingredient(guide.name) {
                    IllustrationTile(name: art, cornerRadius: 16)
                } else {
                    IngredientThumbnail(normalizedName: guide.name, category: guide.category, size: 84)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .overlay(alignment: .topTrailing) {
                if isInPantry {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Color.white)
                        .frame(width: 22, height: 22)
                        .background(Color.olive, in: Circle())
                        .padding(6)
                }
            }
            Text(guide.displayName)
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(8)
        .cardSurface(radius: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(guide.displayName)
        .accessibilityValue(isInPantry ? "Dolabında var" : "")
        .accessibilityAddTraits(.isButton)
    }
}
