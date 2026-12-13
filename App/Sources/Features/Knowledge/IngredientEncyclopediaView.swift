import NeYesemCore
import SwiftUI

/// Searchable grid of illustrated ingredients with a category filter. Needs `KitchenStore` in the
/// environment (pantry badges). Push inside a NavigationStack.
struct IngredientEncyclopediaView: View {
    @Environment(KitchenStore.self) private var store
    @State private var query = ""
    @State private var category: FoodCategory?

    @Environment(\.horizontalSizeClass) private var sizeClass

    private static let compactColumns = [GridItem(.adaptive(minimum: 96, maximum: 140), spacing: Space.s4, alignment: .top)]

    var body: some View {
        let all = KnowledgeContent.illustratedIngredients
        let categories = FoodCategory.allCases.filter { candidate in all.contains { $0.category == candidate } }
        let visible = IngredientGuideLibrary.search(query, in: all)
            .filter { category == nil || $0.category == category }
        let columns = AdaptiveGridColumns.columns(
            for: sizeClass, compact: Self.compactColumns, minimum: 120, spacing: Space.s4, alignment: .top
        )
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s5) {
                categoryFilter(categories)
                if visible.isEmpty {
                    FolioEmptyBlock(
                        title: String(appLocalized: "Malzeme bulunamadı"),
                        message: String(appLocalized: "Başka bir isim dene ya da filtreyi kaldır.")
                    )
                } else {
                    LazyVGrid(columns: columns, alignment: .leading, spacing: Space.s5) {
                        ForEach(visible) { guide in
                            NavigationLink {
                                IngredientDetailView(guide: guide)
                            } label: {
                                IngredientTile(guide: guide, isInPantry: isInPantry(guide.name))
                            }
                            .buttonStyle(PressableRowStyle())
                            .accessibilityIdentifier("encyclopedia.\(Illustration.slug(guide.name))")
                        }
                    }
                }
            }
            .screenMargin()
            .padding(.top, Space.s2)
            .padding(.bottom, Space.s8)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Malzeme Ansiklopedisi")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Malzeme ara")
        .accessibilityIdentifier("knowledge.encyclopedia")
    }

    /// Category filter as an underlined word bar (SYSTEM.md §5.9).
    private func categoryFilter(_ categories: [FoodCategory]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s2) {
                FolioWord(String(appLocalized: "Tümü"), isSelected: category == nil) {
                    category = nil
                }
                ForEach(categories, id: \.self) { item in
                    FolioWord(item.displayName.localizedKey, isSelected: category == item) {
                        category = category == item ? nil : item
                    }
                }
            }
        }
    }

    private func isInPantry(_ name: String) -> Bool {
        store.inventory.contains { IngredientMatcher.matches(pantry: $0.normalizedName, recipe: name) }
    }
}

/// Grid item: ingredient plate, name, "dolabında" in olive when the pantry has it.
struct IngredientTile: View {
    let guide: IngredientGuide
    var isInPantry = false

    var body: some View {
        VStack(alignment: .center, spacing: Space.s2) {
            PlateImage(ingredient: guide.name, size: .m)
            Text(verbatim: guide.localizedName)
                .typeStyle(.meta)
                .foregroundStyle(Color.ink)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            if isInPantry {
                Text("Dolabında var")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.olive)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(guide.localizedName)
        .accessibilityValue(isInPantry ? "Dolabında var" : "")
        .accessibilityAddTraits(.isButton)
    }
}
