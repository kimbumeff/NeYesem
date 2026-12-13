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
        String(appLocalized: "Ocak"), String(appLocalized: "Şubat"), String(appLocalized: "Mart"),
        String(appLocalized: "Nisan"), String(appLocalized: "Mayıs"), String(appLocalized: "Haziran"),
        String(appLocalized: "Temmuz"), String(appLocalized: "Ağustos"), String(appLocalized: "Eylül"),
        String(appLocalized: "Ekim"), String(appLocalized: "Kasım"), String(appLocalized: "Aralık")
    ]
    /// First letter of each month name (Turkish: O Ş M N M H T A E E K A).
    private static let monthLetters = monthNames.map { String($0.prefix(1)) }
    private static let recipeLimit = 10

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                hero
                pantryBlock
                if guide.hasNotes { notesSection }
                seasonSection
                shelfLifeSection
                substitutionsSection
                recipesSection
                techniquesSection
            }
            .screenMargin()
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s10)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(guide.localizedName)
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: addedToShopping)
        .accessibilityIdentifier("ingredient.detail.\(Illustration.slug(guide.name))")
    }

    // MARK: Hero

    private var hero: some View {
        HStack(alignment: .center, spacing: Space.s4) {
            VStack(alignment: .leading, spacing: Space.s2) {
                Kicker(guide.category.displayName.localizedKey)
                Text(verbatim: guide.localizedName)
                    .typeStyle(.display)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if isInSeasonNow {
                    Text("Tam mevsimi")
                        .typeStyle(.meta)
                        .foregroundStyle(Color.olive)
                }
            }
            Spacer(minLength: 0)
            PlateImage(ingredient: guide.name, size: .l)
        }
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

    private var pantryBlock: some View {
        let items = pantryItems
        let onList = isOnShoppingList || addedToShopping
        return VStack(alignment: .leading, spacing: Space.s3) {
            Rule(.section)
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(items.isEmpty ? LocalizedStringKey("Dolabında yok") : LocalizedStringKey("Dolabında var"))
                    .typeStyle(.rowTitle)
                    .foregroundStyle(items.isEmpty ? Color.ink : Color.olive)
                Text(verbatim: pantryDetail(items))
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ingredient.pantryStatus")

            Button {
                store.addShopping(text: guide.name)
                analytics.log(.shoppingItemAdded(source: "encyclopedia"))
                addedToShopping = true
            } label: {
                Text(onList ? LocalizedStringKey("Alışveriş listende") : LocalizedStringKey("Alışveriş listesine ekle"))
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(onList)
            .accessibilityIdentifier("ingredient.addToShopping")
        }
    }

    private func pantryDetail(_ items: [InventoryItem]) -> String {
        guard let item = items.first else { return String(appLocalized: "Listene ekleyip bir sonraki alışverişte alabilirsin.") }
        var parts: [String] = []
        if let quantity = item.quantityText { parts.append(quantity) }
        if let left = store.daysLeft(item) { parts.append(Self.daysText(left)) }
        if items.count > 1 { parts.append(String(appLocalized: "\(items.count) kayıt")) }
        return parts.isEmpty ? IngredientNames.displayStored(item.displayName) : parts.joined(separator: " · ")
    }

    private static func daysText(_ left: Int) -> String {
        if left < 0 { return String(appLocalized: "Geçti") }
        if left == 0 { return String(appLocalized: "Bugün") }
        if left == 1 { return String(appLocalized: "Yarın") }
        return String(appLocalized: "\(left) gün kaldı")
    }

    // MARK: Notes

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: Theme.sectionGap) {
            if let choose = guide.displayChoose {
                note(title: String(appLocalized: "Nasıl seçilir?"), text: choose)
            }
            if let storeText = guide.displayStore {
                note(title: String(appLocalized: "Nasıl saklanır?"), text: storeText)
            }
        }
    }

    private func note(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(title)
            Text(verbatim: text)
                .typeStyle(.reading)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Season

    @ViewBuilder
    private var seasonSection: some View {
        if let months = SeasonalProduce.months(for: guide.name) {
            let current = SeasonalProduce.month(of: .now, in: Calendar.current)
            VStack(alignment: .leading, spacing: Space.s3) {
                SectionHeader(String(appLocalized: "Mevsimi"))
                HStack(spacing: Space.s1) {
                    ForEach(1...12, id: \.self) { month in
                        seasonCell(letter: Self.monthLetters[month - 1], isActive: months.contains(month), isCurrent: month == current)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Mevsim ayları")
                .accessibilityValue(seasonDescription(months))
            }
        }
    }

    /// Month letter: in season = `ink` with a 2pt underline; current month = small coral dot.
    private func seasonCell(letter: String, isActive: Bool, isCurrent: Bool) -> some View {
        VStack(spacing: Space.s1) {
            Text(verbatim: letter)
                .typeStyle(.numeralS)
                .foregroundStyle(isActive ? Color.ink : Color.ruleStrong)
            Rectangle()
                .fill(isActive ? Color.ink : Color.rule)
                .frame(height: isActive ? Rule.heavyWidth : 1)
            Circle()
                .fill(isCurrent ? Color.accent : Color.clear)
                .frame(width: Space.s1, height: Space.s1)
        }
        .frame(maxWidth: .infinity)
    }

    private func seasonDescription(_ months: Set<Int>) -> String {
        months.sorted().map { Self.monthNames[$0 - 1] }.joined(separator: ", ")
    }

    // MARK: Shelf life

    @ViewBuilder
    private var shelfLifeSection: some View {
        if let rule = ShelfLife.rule(for: guide.name, category: guide.category) {
            VStack(alignment: .leading, spacing: Space.s3) {
                SectionHeader(String(appLocalized: "Ne kadar dayanır?"))
                HStack(alignment: .top, spacing: Space.s3) {
                    ForEach(StorageLocation.allCases, id: \.self) { storage in
                        shelfCell(storage: storage, days: rule.days(in: storage),
                                  isRecommended: storage == rule.defaultStorage)
                    }
                }
                Text("Tahmini sürelerdir; kokusu, görüntüsü ve son tüketim tarihi her zaman önce gelir.")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func shelfCell(storage: StorageLocation, days: Int?, isRecommended: Bool) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Kicker(storage.displayName.localizedKey, color: isRecommended ? .ink : .inkSoft)
            Text(verbatim: days.map(KnowledgeFormat.shelfLife(days:)) ?? "—")
                .typeStyle(.numeralM)
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(isRecommended ? LocalizedStringKey("Önerilen") : LocalizedStringKey(" "))
                .typeStyle(.footnote)
                .foregroundStyle(Color.olive)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(storage.displayName.localizedKey)
        .accessibilityValue((days.map(KnowledgeFormat.shelfLife(days:)) ?? String(appLocalized: "Önerilmez"))
                            + (isRecommended ? String(appLocalized: ", önerilen") : ""))
    }

    // MARK: Substitutions

    @ViewBuilder
    private var substitutionsSection: some View {
        let swaps = Substitutions.substitutes(for: guide.name)
        if !swaps.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(String(appLocalized: "Yoksa ne kullanırım?"))
                ForEach(Array(swaps.enumerated()), id: \.offset) { _, swap in
                    VStack(alignment: .leading, spacing: Space.s1) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(verbatim: IngredientNames.display(swap.substitute))
                                .typeStyle(.rowTitle)
                                .foregroundStyle(Color.ink)
                            Spacer()
                            if swap.ratio != 1 {
                                Text(verbatim: "1 → \(KnowledgeFormat.number(swap.ratio))")
                                    .typeStyle(.numeralS)
                                    .foregroundStyle(Color.inkSoft)
                            }
                        }
                        Text(verbatim: swap.displayNote)
                            .typeStyle(.meta)
                            .foregroundStyle(Color.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, Theme.rowPadding)
                    .accessibilityElement(children: .combine)
                    Rule(.hair)
                }
            }
        }
    }

    // MARK: Recipes

    @ViewBuilder
    private var recipesSection: some View {
        let recipeIds = Set(IngredientGuideLibrary.recipes(using: guide.name, in: store.allRecipes).map(\.id))
        let matches = store.safeMatches.filter { recipeIds.contains($0.recipe.id) }
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(String(appLocalized: "Bu malzemeyle yapılabilecek tarifler"), count: matches.count)
                ForEach(matches.prefix(Self.recipeLimit)) { match in
                    NavigationLink {
                        RecipeDetailView(recipe: match.recipe, source: "encyclopedia")
                    } label: {
                        RuledRecipeRow(match: match, detail: .missingCount)
                    }
                    .buttonStyle(PressableRowStyle())
                }
            }
        }
    }

    // MARK: Techniques

    @ViewBuilder
    private var techniquesSection: some View {
        let guides = KnowledgeContent.techniques.filter { $0.mentions(ingredient: guide.name) }
        if !guides.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(String(appLocalized: "Püf noktaları"))
                ForEach(guides.prefix(3)) { technique in
                    NavigationLink {
                        TechniqueGuideDetailView(guide: technique)
                    } label: {
                        TechniqueGuideRow(guide: technique)
                    }
                    .buttonStyle(PressableRowStyle())
                }
            }
        }
    }
}
