import NeYesemCore
import SwiftUI

/// One ingredient: artwork, pantry status, choose/store tips, season, shelf life, swaps,
/// recipes that use it and related technique guides. Needs `KitchenStore` and `AppAnalytics`.
struct IngredientDetailView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AppAnalytics.self) private var analytics
    let guide: IngredientGuide
    @State private var addedToShopping = false

    private static let monthNames = [
        String(localized: "Ocak"), String(localized: "Şubat"), String(localized: "Mart"),
        String(localized: "Nisan"), String(localized: "Mayıs"), String(localized: "Haziran"),
        String(localized: "Temmuz"), String(localized: "Ağustos"), String(localized: "Eylül"),
        String(localized: "Ekim"), String(localized: "Kasım"), String(localized: "Aralık")
    ]
    /// First letter of each month name (Turkish: O Ş M N M H T A E E K A).
    private static let monthLetters = monthNames.map { String($0.prefix(1)) }
    private static let recipeLimit = 10

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                hero
                pantryCard
                if guide.hasNotes { notesSection }
                seasonSection
                shelfLifeSection
                substitutionsSection
                recipesSection
                techniquesSection
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(guide.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: addedToShopping)
        .accessibilityIdentifier("ingredient.detail.\(Illustration.slug(guide.name))")
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            Group {
                if let art = Illustration.ingredient(guide.name) {
                    IllustrationTile(name: art, cornerRadius: Theme.cornerRadius)
                } else {
                    RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                        .fill(Color.well)
                        .overlay {
                            Image(systemName: guide.category.symbolName)
                                .font(.system(size: 64, weight: .medium))
                                .foregroundStyle(Color.inkSoft)
                        }
                        .accessibilityHidden(true)
                }
            }
            .frame(height: 240)
            .softShadow()

            Text(guide.displayName)
                .font(.display(32))
                .foregroundStyle(Color.ink)
            HStack(spacing: 8) {
                MetaPill(symbol: guide.category.symbolName, text: guide.category.displayName.localizedKey, tint: .olive)
                if isInSeasonNow {
                    MetaPill(symbol: "leaf.fill", text: String(localized: "Tam mevsimi"), tint: .saffron)
                }
            }
        }
        .padding(.top, 8)
    }

    private var isInSeasonNow: Bool {
        SeasonalProduce.isInSeason(guide.name, month: SeasonalProduce.month(of: .now, in: Calendar.current))
    }

    // MARK: Pantry

    private var pantryItems: [InventoryItem] {
        store.inventory.filter { IngredientMatcher.matches(pantry: $0.normalizedName, recipe: guide.name) }
    }

    private var isOnShoppingList: Bool {
        store.shopping.contains { !$0.isChecked && IngredientMatcher.matches(pantry: $0.normalizedName, recipe: guide.name) }
    }

    private var pantryCard: some View {
        let items = pantryItems
        let onList = isOnShoppingList || addedToShopping
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: items.isEmpty ? "cabinet" : "checkmark.seal.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(items.isEmpty ? Color.inkSoft : Color.olive)
                    .frame(width: 44, height: 44)
                    .background((items.isEmpty ? Color.well : Color.olive.opacity(0.14)), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(items.isEmpty ? "Dolabında yok" : "Dolabında var")
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                    Text(pantryDetail(items))
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ingredient.pantryStatus")

            Button {
                store.addShopping(text: guide.name)
                analytics.log(.shoppingItemAdded(source: "encyclopedia"))
                addedToShopping = true
            } label: {
                Label(onList ? "Alışveriş listende" : "Alışveriş listesine ekle",
                      systemImage: onList ? "checkmark.circle.fill" : "cart.badge.plus")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(onList)
            .accessibilityIdentifier("ingredient.addToShopping")
        }
        .padding(16)
        .cardSurface()
    }

    private func pantryDetail(_ items: [InventoryItem]) -> String {
        guard let item = items.first else { return String(localized: "Listene ekleyip bir sonraki alışverişte alabilirsin.") }
        var parts: [String] = []
        if let quantity = item.quantityText { parts.append(quantity) }
        if let left = store.daysLeft(item) { parts.append(ShelfLife.localizedBadgeText(daysLeft: left)) }
        if items.count > 1 { parts.append(String(localized: "\(items.count) kayıt")) }
        return parts.isEmpty ? item.displayName : parts.joined(separator: " · ")
    }

    // MARK: Notes

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let choose = guide.choose {
                noteCard(title: String(localized: "Nasıl seçilir?"), symbol: "hand.point.up.left.fill", tint: .tomato, text: choose)
            }
            if let storeText = guide.store {
                noteCard(title: String(localized: "Nasıl saklanır?"), symbol: "archivebox.fill", tint: .plum, text: storeText)
            }
        }
    }

    private func noteCard(title: String, symbol: String, tint: Color, text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.system(.headline, design: .serif, weight: .bold))
                .foregroundStyle(tint)
            Text(text)
                .font(.body)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    // MARK: Season

    @ViewBuilder
    private var seasonSection: some View {
        if let months = SeasonalProduce.months(for: guide.name) {
            let current = SeasonalProduce.month(of: .now, in: Calendar.current)
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: String(localized: "Mevsimi"), symbol: "calendar", tint: .saffron)
                HStack(spacing: 4) {
                    ForEach(1...12, id: \.self) { month in
                        let active = months.contains(month)
                        VStack(spacing: 4) {
                            Text(Self.monthLetters[month - 1])
                                .font(.system(.caption, design: .rounded, weight: .bold))
                                .foregroundStyle(active ? Color.white : Color.inkSoft)
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background(active ? Color.saffron : Color.well,
                                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            Circle()
                                .fill(month == current ? Color.tomato : Color.clear)
                                .frame(width: 5, height: 5)
                        }
                    }
                }
                .padding(14)
                .cardSurface()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Mevsim ayları")
                .accessibilityValue(seasonDescription(months))
            }
        }
    }

    private func seasonDescription(_ months: Set<Int>) -> String {
        months.sorted().map { Self.monthNames[$0 - 1] }.joined(separator: ", ")
    }

    // MARK: Shelf life

    @ViewBuilder
    private var shelfLifeSection: some View {
        if let rule = ShelfLife.rule(for: guide.name, category: guide.category) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: String(localized: "Ne kadar dayanır?"), symbol: "clock.fill", tint: .amber)
                HStack(spacing: 10) {
                    ForEach(StorageLocation.allCases, id: \.self) { storage in
                        shelfCell(storage: storage, days: rule.days(in: storage),
                                  isRecommended: storage == rule.defaultStorage)
                    }
                }
                Text("Tahmini sürelerdir; kokusu, görüntüsü ve son tüketim tarihi her zaman önce gelir.")
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
            }
        }
    }

    private func shelfCell(storage: StorageLocation, days: Int?, isRecommended: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: Self.symbol(for: storage))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isRecommended ? Color.olive : Color.inkSoft)
                .accessibilityHidden(true)
            Text(storage.displayName.localizedKey)
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.inkSoft)
            Text(days.map(KnowledgeFormat.shelfLife(days:)) ?? "—")
                .font(.rounded(.headline, weight: .bold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(isRecommended ? "Önerilen" : " ")
                .font(.system(.caption2, design: .rounded, weight: .bold))
                .foregroundStyle(Color.olive)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .cardSurface(radius: 16)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isRecommended ? Color.olive.opacity(0.6) : Color.clear, lineWidth: 1.5)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(storage.displayName.localizedKey)
        .accessibilityValue((days.map(KnowledgeFormat.shelfLife(days:)) ?? String(localized: "Önerilmez"))
                            + (isRecommended ? String(localized: ", önerilen") : ""))
    }

    private static func symbol(for storage: StorageLocation) -> String {
        switch storage {
        case .dolap: return "cabinet.fill"
        case .buzdolabi: return "refrigerator.fill"
        case .dondurucu: return "snowflake"
        }
    }

    // MARK: Substitutions

    @ViewBuilder
    private var substitutionsSection: some View {
        let swaps = Substitutions.substitutes(for: guide.name)
        if !swaps.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: String(localized: "Yoksa ne kullanırım?"), symbol: "arrow.triangle.swap", tint: .plum)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(swaps.enumerated()), id: \.offset) { index, swap in
                        if index > 0 { Divider().overlay(Color.rule) }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(TextNormalizer.capitalizedTurkish(swap.substitute))
                                    .font(.headline)
                                    .foregroundStyle(Color.ink)
                                Spacer()
                                if swap.ratio != 1 {
                                    MetaPill(symbol: "scalemass.fill",
                                             text: "1 → \(KnowledgeFormat.number(swap.ratio))", tint: .plum)
                                }
                            }
                            Text(swap.note)
                                .font(.subheadline)
                                .foregroundStyle(Color.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 12)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 16)
                .cardSurface()
            }
        }
    }

    // MARK: Recipes

    @ViewBuilder
    private var recipesSection: some View {
        let recipeIds = Set(IngredientGuideLibrary.recipes(using: guide.name, in: store.allRecipes).map(\.id))
        let matches = store.safeMatches.filter { recipeIds.contains($0.recipe.id) }
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: String(localized: "Bu malzemeyle yapılabilecek tarifler"), trailing: "\(matches.count)",
                               symbol: "fork.knife", tint: .tomato)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 14) {
                        ForEach(matches.prefix(Self.recipeLimit)) { match in
                            NavigationLink {
                                RecipeDetailView(recipe: match.recipe, source: "encyclopedia")
                            } label: {
                                RecipeCard(match: match)
                            }
                            .buttonStyle(PressableCardStyle())
                            .railScrollTransition()
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
                .scrollTargetBehavior(.viewAligned)
                .padding(.horizontal, -20)
                .padding(.vertical, -12)
            }
        }
    }

    // MARK: Techniques

    @ViewBuilder
    private var techniquesSection: some View {
        let guides = KnowledgeContent.techniques.filter { $0.mentions(ingredient: guide.name) }
        if !guides.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: String(localized: "Püf noktaları"), symbol: "graduationcap.fill", tint: .plum)
                ForEach(guides.prefix(3)) { technique in
                    NavigationLink {
                        TechniqueGuideDetailView(guide: technique)
                    } label: {
                        TechniqueGuideRow(guide: technique)
                    }
                    .buttonStyle(PressableCardStyle())
                }
            }
        }
    }
}
