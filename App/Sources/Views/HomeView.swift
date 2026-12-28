import NeYesemCore
import SwiftUI

/// Ana Sayfa (docs/design/screens/home.md): one plate answers "what tonight?", then the pantry
/// shelf, cookable rows, the category index, this week, one collection and quiet links.
/// Pattern order: masthead → counter shelf → ruled list → index → statement → one photo → links.
struct HomeView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(RemoteFlags.self) private var flags
    let onAddTapped: () -> Void
    let onShowRecipes: () -> Void
    var onShowPantry: () -> Void = {}
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var isProfilePresented = false
    @State private var isChefPresented = false
    @Environment(\.dynamicTypeSize) private var homeTypeSize
    @State private var screenWidth: CGFloat = 0
    /// Index in the current meal-time rotation.
    @State private var heroShuffle = 0

    /// Cookable rows under the masthead (spec ⑤: at most 4).
    private static let cookListLimit = 4
    /// Cookable rows on the iPad right page (home.md "iPad": 8 rows).
    private static let spreadCookListLimit = 8

    private var isSpread: Bool {
        !homeTypeSize.isAccessibilitySize && SpreadLayout.isSpread(sizeClass: horizontalSizeClass, width: screenWidth)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if isSpread {
                        spreadContent
                    } else {
                        columnContent
                    }
                }
                .padding(.bottom, Space.s8)
            }
            .contentMargins(.bottom, Space.s6, for: .scrollContent)
            .readableContentWidth(SpreadLayout.contentWidth(isSpread: isSpread))
            .readsWidth($screenWidth)
            .paperBackground()
            .navigationTitle("Ne Yesem?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isProfilePresented = true
                    } label: {
                        Image(systemName: "person.crop.circle")
                    }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel(Text(verbatim: String(appLocalized: "Profil ve tercihler")))
                    .accessibilityIdentifier("home_profile")
                }
            }
            .sheet(isPresented: $isProfilePresented) { ProfileView() }
            .sheet(isPresented: $isChefPresented) { ChefView() }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0, source: "home") }
            .navigationDestination(for: RecipeCategory.self) { CategoryRecipesView(category: $0) }
        }
    }

    // MARK: Layouts

    /// iPhone (and narrow windows): one column in spec order.
    private var columnContent: some View {
        VStack(alignment: .leading, spacing: Theme.sectionGap) {
            mastheadSection
            if !store.inventory.isEmpty {
                HomeCounterShelf(onShowAll: onShowPantry)
                cookNowSection(limit: Self.cookListLimit)
            }
            likedSection
            categoryIndex
                .screenMargin()
            if flags.isMealPlannerEnabled {
                HomeWeekStatement()
                    .screenMargin()
            }
            HomeFeaturedCollection(remoteJSON: flags.curatedCollectionsJSON)
            linkList
                .screenMargin()
        }
    }

    /// iPad: left page masthead, shelf and the collection photo; right page the cookable list,
    /// the index, this week and the links. Each section keeps its own screen margin, so the
    /// columns sit side by side without an extra gutter; the left page is clipped so the hero
    /// plate's bleed stops at the fold instead of running under the right page.
    private var spreadContent: some View {
        SpreadColumns(spacing: 0) {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                mastheadSection
                if !store.inventory.isEmpty {
                    HomeCounterShelf(onShowAll: onShowPantry)
                }
                HomeFeaturedCollection(remoteJSON: flags.curatedCollectionsJSON)
            }
            .clipped()
        } trailing: {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                if !store.inventory.isEmpty {
                    cookNowSection(limit: Self.spreadCookListLimit)
                }
                likedSection
                categoryIndex
                    .screenMargin()
                if flags.isMealPlannerEnabled {
                    HomeWeekStatement()
                        .screenMargin()
                }
                linkList
                    .screenMargin()
            }
        }
    }

    // MARK: ① Masthead

    private var mastheadSection: some View {
        var hour = Calendar.current.component(.hour, from: Date.now)
        #if DEBUG && targetEnvironment(simulator)
        // Keep the one-missing lunch fixture stable across runner time zones.
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-uiTesting") && arguments.contains("-kitchenLunchFixture") {
            hour = 12
        }
        #endif
        let slot = MealSlot(hour: hour)
        return VStack(alignment: .leading, spacing: Space.s3) {
            HStack(spacing: Space.s2) {
                Image(systemName: HomeMastheadText.symbol(for: slot))
                    .foregroundStyle(Color.cobalt)
                    .accessibilityHidden(true)
                Kicker(HomeMastheadText.kicker(for: Date.now, slot: slot))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Rule().layoutPriority(-1)
            }
            .padding(.top, Space.s3)
            mastheadContent(slot: slot, hour: hour)
        }
        .screenMargin()
    }

    @ViewBuilder
    private func mastheadContent(slot: MealSlot, hour: Int) -> some View {
        if store.inventory.isEmpty {
            HomeEmptyPlate(
                title: String(appLocalized: "Dolabın henüz boş"),
                message: String(appLocalized: "Elindekileri ekle, ne pişireceğini hemen gösterelim."),
                actionTitle: String(appLocalized: "Dolabını doldur"),
                actionIdentifier: "home_onboarding_add",
                action: onAddTapped
            )
        } else {
            filledMasthead(slot: slot, hour: hour)
        }
    }

    @ViewBuilder
    private func filledMasthead(slot: MealSlot, hour: Int) -> some View {
        let ready = store.cookableNow.count
        let oneAwayMatches = store.safeMatches.filter { $0.tier == .oneMissing }
        // Time-of-day pick that is never a drink or a dessert.
        let picked = HeroRecipePicker.pick(cookable: store.cookableNow, oneAway: oneAwayMatches, hour: hour)
        let suggestions = heroSuggestions(startingWith: picked)
        let featured = suggestions.isEmpty ? nil : suggestions[heroShuffle % suggestions.count]
        let spokenLabel = String(appLocalized: "\(ready) tarif şimdi hazır, \(oneAwayMatches.count) tarif bir malzeme uzakta")
        if let featured {
            VStack(alignment: .leading, spacing: Space.s4) {
                heroLink(featured: featured, slot: slot)
                    .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: store.cookableNow.count)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(spokenLabel)
                    .accessibilityValue(Text("Öneri: \(featured.recipe.displayTitle)") + Text(verbatim: ". " + HomeMastheadText.facts(for: featured.recipe) + HomeMastheadText.spokenMissing(featured)))
                    .accessibilityIdentifier("home_cta")
                    .contextMenu { heroMenu(featured) }
                heroActions(featured, canShuffle: suggestions.count > 1)
                if featured.tier != .canCookNow {
                    Button {
                        isChefPresented = true
                    } label: {
                        Label {
                            Text("Ya da Şef elindekilerden bir şey bulsun")
                        } icon: {
                            Image(systemName: "arrow.right")
                        }
                        .labelStyle(HomeTrailingIconLabelStyle())
                    }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("home_chef_suggest")
                }
            }
        } else {
            Button {
                isProfilePresented = true
            } label: {
                HomeEmptyPlateLabel(
                    title: String(appLocalized: "Tercihlerinle uygun tarif kalmadı"),
                    message: String(appLocalized: "Alerji ve sevmediklerin tüm tarifleri eledi. Profil'den tercihlerini gözden geçirmeyi dene."),
                    actionTitle: String(appLocalized: "Tercihlerini gözden geçir")
                )
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityElement(children: .combine)
            .accessibilityLabel(spokenLabel)
            .accessibilityIdentifier("home_cta")
        }
    }

    /// Start with the meal-time pick, even if it needs one ingredient. Cycle only
    /// through eligible alternatives, so a drink never enables a dead shuffle button.
    private func heroSuggestions(startingWith picked: RecipeMatch?) -> [RecipeMatch] {
        guard let picked else { return [] }
        let alternatives = store.cookableNow.filter {
            $0.id != picked.id && !HeroRecipePicker.excludedCategories.contains($0.recipe.category)
        }
        return [picked] + alternatives
    }

    private func heroActions(_ featured: RecipeMatch, canShuffle: Bool) -> some View {
        HStack(spacing: Space.s3) {
            NavigationLink(value: featured.recipe) {
                HStack(spacing: Space.s2) {
                    Text("Tarifi aç")
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right")
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("home_open_recipe")
            if canShuffle {
                Button {
                    heroShuffle += 1
                } label: {
                    Image(systemName: "shuffle")
                        .font(.system(size: 20, weight: .semibold))
                        .frame(width: HomeLayout.shuffleSize, height: HomeLayout.shuffleSize)
                        .foregroundStyle(Color.ink)
                        .cardSurface(cornerRadius: Radius.control)
                }
                .buttonStyle(PressableRowStyle())
                .accessibilityLabel("Başka öner")
                .accessibilityIdentifier("home_shuffle")
                .sensoryFeedback(.selection, trigger: heroShuffle)
            }
        }
    }

    /// Both the artwork and primary action lead to the dish actually shown.
    private func heroLink(featured: RecipeMatch, slot: MealSlot) -> some View {
        NavigationLink(value: featured.recipe) {
            HomeMastheadDish(match: featured, leadIn: HomeMastheadText.leadIn(for: slot), isSpread: isSpread)
        }
        .buttonStyle(PressableRowStyle())
    }

    @ViewBuilder
    private func heroMenu(_ match: RecipeMatch) -> some View {
        Button {
            store.toggleFavorite(match.recipe)
        } label: {
            if store.isFavorite(match.recipe) {
                Label("Favorilerden çıkar", systemImage: "heart.slash")
            } else {
                Label("Favorilere ekle", systemImage: "heart")
            }
        }
        if !match.missing.isEmpty {
            Button {
                _ = store.addMissingToShopping(match)
            } label: {
                Label("Eksikleri alışveriş listesine ekle", systemImage: "cart.badge.plus")
            }
        }
        ShareLink(
            item: RecipeShareRenderer.message(for: match.recipe),
            subject: Text(verbatim: match.recipe.displayTitle)
        ) {
            Label("Tarifi paylaş", systemImage: "square.and.arrow.up")
        }
    }

    // MARK: ⑤ Cookable list

    @ViewBuilder
    private func cookNowSection(limit: Int) -> some View {
        let cookable = store.cookableNow
        if !cookable.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                HomeCookListHeader(count: cookable.count, onShowAll: onShowRecipes)
                    .padding(.bottom, Space.s2)
                ForEach(Array(cookable.prefix(limit))) { match in
                    NavigationLink(value: match.recipe) {
                        RuledRecipeRow(match: match)
                    }
                    .buttonStyle(PressableRowStyle())
                }
            }
            .screenMargin()
        }
    }

    // MARK: Liked

    /// "En çok beğendiklerin": recipes rated "Beğendim" after cooking, most cooked first.
    @ViewBuilder
    private var likedSection: some View {
        let liked = store.mostLikedMatches(limit: Self.likedListLimit)
        if !liked.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(String(appLocalized: "En çok beğendiklerin"))
                    .padding(.bottom, Space.s1)
                    .accessibilityIdentifier("home_liked_header")
                ForEach(liked) { match in
                    NavigationLink(value: match.recipe) {
                        RuledRecipeRow(match: match)
                    }
                    .buttonStyle(PressableRowStyle())
                }
            }
            .screenMargin()
        }
    }

    private static let likedListLimit = 4

    // MARK: ⑥ Index

    private var categoryIndex: some View {
        let counts = Dictionary(grouping: store.safeMatches, by: { $0.recipe.category }).mapValues(\.count)
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader(String(appLocalized: "Kategoriler"))
                .padding(.bottom, Space.s1)
            ForEach(Array(RecipeCategory.allCases.enumerated()), id: \.element) { index, category in
                NavigationLink(value: category) {
                    ContentsListRow(
                        title: category.displayName.localizedKey,
                        count: counts[category] ?? 0,
                        countColor: category.tint,
                        number: index + 1
                    )
                }
                .buttonStyle(PressableRowStyle())
                .accessibilityIdentifier("home_category_\(category.rawValue)")
            }
        }
    }

    // MARK: ⑨ Links

    private var linkList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rule(.hair)
            NavigationLink {
                FavoritesView()
            } label: {
                HomeLinkRow(title: String(appLocalized: "Tarif defterim"), count: store.preferences.favoriteRecipeIds.count)
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityIdentifier("home_favorites")
            if flags.isChefChatEnabled {
                NavigationLink {
                    ChefChatView()
                } label: {
                    HomeLinkRow(title: String(appLocalized: "Şef'e sor"))
                }
                .buttonStyle(PressableRowStyle())
                .accessibilityIdentifier("home_chef_chat")
            }
            NavigationLink {
                KitchenGuideHub(remoteJSON: flags.curatedCollectionsJSON)
            } label: {
                HomeLinkRow(title: String(appLocalized: "Mutfak rehberi"))
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityIdentifier("home_kitchen_guide")
        }
    }
}

// MARK: - Masthead text

/// Kicker ("SALI · AKŞAM") and the lead-in above the dish ("Bu akşam").
private enum HomeMastheadText {
    static func kicker(for date: Date, slot: MealSlot) -> String {
        let weekday = date.formatted(Date.FormatStyle(locale: AppLocale.locale).weekday(.wide))
        return "\(weekday) · \(mealWord(for: slot))"
    }

    static func symbol(for slot: MealSlot) -> String {
        switch slot {
        case .breakfast: return "sunrise.fill"
        case .lunch: return "sun.max.fill"
        case .dinner: return "sunset.fill"
        case .lateNight: return "moon.stars.fill"
        }
    }

    static func mealWord(for slot: MealSlot) -> String {
        switch slot {
        case .breakfast: return String(appLocalized: "Sabah")
        case .lunch: return String(appLocalized: "Öğle")
        case .dinner: return String(appLocalized: "Akşam")
        case .lateNight: return String(appLocalized: "Gece")
        }
    }

    static func leadIn(for slot: MealSlot) -> String {
        switch slot {
        case .breakfast: return String(appLocalized: "Bu sabah")
        case .lunch: return String(appLocalized: "Öğlene")
        case .dinner: return String(appLocalized: "Bu akşam")
        case .lateNight: return String(appLocalized: "Gece için")
        }
    }

    static func missing(_ match: RecipeMatch) -> String? {
        guard let ingredient = match.missing.first else { return nil }
        let count = match.missingCount
        let label = String(appLocalized: "\(count) malzeme eksik")
        return "\(label): \(ingredient.localizedName)"
    }

    static func spokenMissing(_ match: RecipeMatch) -> String {
        missing(match).map { ". " + $0 } ?? ""
    }

    /// "20 dk · 2 kişi · kolay"
    static func facts(for recipe: Recipe) -> String {
        let servingCount: Int = recipe.servings
        let minutes: Int = recipe.cookingTimeMinutes
        let servings: String = String(appLocalized: "\(servingCount) kişi")
        let difficulty: String = recipe.difficulty.displayName.localizedKey.lowercased(with: AppLocale.locale)
        return String(appLocalized: "\(minutes) dk · \(servings) · \(difficulty)")
    }
}

// MARK: - Masthead pieces

/// The recommendation remains one navigation target, including the ingredients and facts.
private struct HomeMastheadDish: View {
    let match: RecipeMatch
    let leadIn: String
    let isSpread: Bool

    @Environment(KitchenStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPlateVisible = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            headline
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let missing = HomeMastheadText.missing(match) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Image(systemName: "basket")
                    Text(verbatim: missing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .typeStyle(.callout)
                .fontWeight(.semibold)
                .foregroundStyle(Color.cobalt)
            } else if let soonest = spoilingSoon.first,
               let word = FreshnessRing.word(daysLeft: soonest.days) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Image(systemName: "leaf.fill")
                        .foregroundStyle(FreshnessRing.tint(daysLeft: soonest.days))
                    Text(verbatim: "\(IngredientNames.displayStored(soonest.item.displayName)): \(word)")
                        .typeStyle(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            stage
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var dishName: String {
        AppLocale.isTurkish ? match.recipe.displayTitle.lowercased(with: AppLocale.locale) : match.recipe.displayTitle
    }

    private var headline: some View {
        let dish: Text = Text(verbatim: dishName).italic().foregroundColor(Color.accent)
        let sentence: Text = match.tier == .canCookNow
            ? Text("\(leadIn) \(dish) var.")
            : Text(verbatim: match.recipe.displayTitle)
        return sentence
            .typeStyle(.display)
            .foregroundStyle(Color.ink)
    }

    /// Owned ingredients of this dish that spoil within three days, soonest first.
    private var spoilingSoon: [(item: InventoryItem, days: Int)] {
        let owned = Set(match.owned.map { Illustration.slug($0.name) })
        return store.inventory
            .filter { owned.contains(Illustration.slug($0.normalizedName)) }
            .compactMap { item in store.daysLeft(item).map { (item: item, days: $0) } }
            .filter { $0.days <= HomeLayout.soonDays }
            .sorted { $0.days < $1.days }
    }

    /// Up to three owned ingredients that have artwork, for the still life.
    private var props: [String] {
        Array(match.owned.lazy.map(\.name).filter { Illustration.ingredient($0) != nil }.prefix(HomeLayout.propCount))
    }

    private var stage: some View {
        let dish = match.recipe
        let shape = RoundedRectangle(cornerRadius: Radius.hero, style: .continuous)
        return Group {
            if dynamicTypeSize > .xLarge {
                VStack(alignment: .leading, spacing: Space.s2) {
                    Text(verbatim: HomeMastheadText.facts(for: dish))
                        .typeStyle(.callout)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Space.s4)
                        .padding(.top, Space.s4)
                    plate
                        .frame(maxWidth: .infinity)
                }
            } else {
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: Space.s3) {
                        fact("clock", String(appLocalized: "\(dish.cookingTimeMinutes) dk"))
                        fact("person.2", String(appLocalized: "\(dish.servings) kişi"))
                        fact("chart.bar", dish.difficulty.displayName.localizedKey)
                        if !props.isEmpty {
                            HStack(spacing: -Space.s3) {
                                ForEach(Array(props.enumerated()), id: \.offset) { index, name in
                                    PlateImage(ingredient: name, size: .xs)
                                        .rotationEffect(.degrees(HomeLayout.propTilt[index % HomeLayout.propTilt.count]))
                                }
                            }
                            .padding(.top, Space.s1)
                        }
                    }
                    .padding(.leading, Space.s4)
                    .padding(.vertical, Space.s4)
                    .layoutPriority(1)
                    plate.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background {
            KitchenLinen()
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(Color.ink.opacity(0.06)) }
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) {
                isPlateVisible = true
            }
        }
    }

    private func fact(_ symbol: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Image(systemName: symbol)
                .frame(width: Space.s5)
                .foregroundStyle(Color.cobalt)
            Text(verbatim: value)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.ink)
        .typeStyle(.footnote)
        .fontWeight(.semibold)
    }

    private var plate: some View {
        PlateImage(recipe: match.recipe, size: .hero)
            .frame(maxWidth: isSpread ? 320 : 360)
            .padding(.vertical, Space.s2)
            .opacity(isPlateVisible ? 1 : 0)
            .scaleEffect(isPlateVisible || reduceMotion ? 1 : HomeLayout.plateEntryScale)
    }
}

enum HomeLayout {
    static let plateEntryScale: CGFloat = 0.94
    static let propCount = 3
    static let propTilt: [Double] = [-8, 6, -3]
    static let soonDays = 3
    static let shuffleSize: CGFloat = 54
}

/// Empty masthead (empty pantry): ingredient still life, two lines, one tomato action.
private struct HomeEmptyPlate: View {
    let title: String
    let message: String
    let actionTitle: String
    let actionIdentifier: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            HomeEmptyPlateText(title: title, message: message)
            Button(actionTitle, action: action)
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier(actionIdentifier)
        }
    }
}

/// Same masthead as a whole-tappable label (no matching recipe → Profil).
private struct HomeEmptyPlateLabel: View {
    let title: String
    let message: String
    let actionTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            HomeEmptyPlateText(title: title, message: message)
            Label {
                Text(verbatim: actionTitle)
            } icon: {
                Image(systemName: "arrow.right")
            }
            .labelStyle(HomeTrailingIconLabelStyle())
            .typeStyle(.button)
            .foregroundStyle(Color.cobalt)
            .frame(minHeight: Theme.minHit)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct HomeEmptyPlateText: View {
    let title: String
    let message: String

    var body: some View {
        // v3: a still life of ingredients above the sentence, instead of an empty plate.
        VStack(alignment: .leading, spacing: Space.s3) {
            EmptyStill(EmptyStill.pantry)
            Text(verbatim: title)
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: message)
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Title then a trailing glyph ("Tarife bak →").
private struct HomeTrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Space.s1) {
            configuration.title
            configuration.icon
                .imageScale(.small)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - ④ Counter shelf

/// "Önce bunları kullan": perishables in freshness rings, soonest to spoil first.
private struct HomeCounterShelf: View {
    @Environment(KitchenStore.self) private var store
    let onShowAll: () -> Void

    var body: some View {
        let items = store.waitingItems.sorted { lhs, rhs in
            (store.daysLeft(lhs) ?? Int.max) < (store.daysLeft(rhs) ?? Int.max)
        }
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: Space.s3) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Text("Önce bunları kullan")
                        .typeStyle(.title2)
                        .foregroundStyle(Color.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: Space.s2)
                    Button(String(appLocalized: "Tümü"), action: onShowAll)
                        .buttonStyle(TextButtonStyle())
                }
                .screenMargin()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Space.s5) {
                        ForEach(items) { item in
                            // Tap: every recipe that uses this item ("Mantar" → mantarlı tarifler).
                            NavigationLink {
                                IngredientRecipesView(displayName: item.displayName, normalizedName: item.normalizedName)
                            } label: {
                                HomeShelfItem(item: item, daysLeft: store.daysLeft(item))
                            }
                            .buttonStyle(PressableRowStyle())
                            .accessibilityHint(Text("Bu malzemeyle yapılan tarifleri gösterir"))
                            .accessibilityIdentifier("home_shelf_item")
                        }
                    }
                }
                .contentMargins(.horizontal, Theme.screenMargin, for: .scrollContent)
            }
        }
    }
}

private struct HomeShelfItem: View {
    let item: InventoryItem
    let daysLeft: Int?

    @ScaledMetric(relativeTo: .footnote) private var itemWidth: CGFloat = 80

    var body: some View {
        VStack(spacing: Space.s1) {
            FreshnessRing(ingredient: item.normalizedName, daysLeft: daysLeft)
            Text(verbatim: IngredientNames.displayStored(item.displayName))
                .typeStyle(.footnote)
                .fontWeight(.semibold)
                .foregroundStyle(Color.ink)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            if let word = FreshnessRing.word(daysLeft: daysLeft) {
                Text(verbatim: word)
                    .typeStyle(.footnote)
                    .fontWeight(.semibold)
                    .foregroundStyle(daysLeft.map { $0 <= HomeLayout.soonDays } == true ? FreshnessRing.tint(daysLeft: daysLeft) : Color.inkSoft)
                    .lineLimit(2)
            }
        }
        .frame(width: itemWidth)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - ⑤ header

/// `Rule.heavy` + Archivo title (the screen's one headline) + trailing count link to Tarifler.
/// The title stays a separate element whose label is exactly the sentence (UI test).
private struct HomeCookListHeader: View {
    let count: Int
    let onShowAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Rule(.heavy)
            HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                ViewThatFits(in: .horizontal) {
                    Text("Dolabındakilerle yapabileceklerin")
                        .typeStyle(.title2)
                        .fixedSize()
                    Text("Dolabına göre")
                        .typeStyle(.title2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Color.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Dolabındakilerle yapabileceklerin"))
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Space.s2)
                Button(action: onShowAll) {
                    HStack(spacing: Space.s1) {
                        Text(verbatim: "\(count)")
                            .typeStyle(.numeralS)
                        Image(systemName: "chevron.right")
                            .imageScale(.small)
                    }
                }
                .buttonStyle(TextButtonStyle())
                .accessibilityLabel(Text("Tümünü gör, \(count) tarif"))
            }
        }
    }
}

// MARK: - ⑦ This week

private struct HomeWeekStatement: View {
    @Environment(MealPlanStore.self) private var plans

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Rule(.hair)
            SectionHeader(String(appLocalized: "Bu hafta"), variant: .inline)
                .padding(.top, Space.s2)
            Text(verbatim: sentence)
                .typeStyle(.lede)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            NavigationLink {
                MealPlannerView()
            } label: {
                Label {
                    Text(verbatim: actionTitle)
                } icon: {
                    Image(systemName: "arrow.right")
                }
                .labelStyle(HomeTrailingIconLabelStyle())
            }
            .buttonStyle(TextButtonStyle())
            .accessibilityIdentifier("home_meal_planner")
        }
    }

    private var hasPlan: Bool {
        guard let plan = plans.plan else { return false }
        return !plan.isEmpty
    }

    private var sentence: String {
        guard let plan = plans.plan, !plan.isEmpty else {
            return String(appLocalized: "Haftanın menüsü daha yok.")
        }
        return String(appLocalized: "\(plan.days.count) günlük menün hazır · \(plan.recipeIds.count) öğün")
    }

    private var actionTitle: String {
        hasPlan ? String(appLocalized: "Menüyü aç") : String(appLocalized: "Dolabına göre bir dakikada çıkaralım.")
    }
}

// MARK: - ⑧ One photo: featured collection

private struct HomeFeaturedCollection: View {
    @Environment(KitchenStore.self) private var store
    let remoteJSON: String

    /// 4:3 full-bleed picture.
    static let photoAspect: CGFloat = 4 / 3

    var body: some View {
        let entries = CuratedCollectionResolver.nonEmpty(remoteJSON: remoteJSON, store: store)
        if let entry = entries.first {
            VStack(alignment: .leading, spacing: Space.s3) {
                NavigationLink {
                    CuratedCollectionView(collection: entry.collection)
                } label: {
                    label(for: entry)
                }
                .buttonStyle(PressableRowStyle())
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("collection.\(entry.collection.id)")
                if entries.count > 1 {
                    NavigationLink {
                        CuratedCollectionsListView(remoteJSON: remoteJSON)
                    } label: {
                        Label {
                            Text("Tüm koleksiyonlar")
                        } icon: {
                            Image(systemName: "arrow.right")
                        }
                        .labelStyle(HomeTrailingIconLabelStyle())
                    }
                    .buttonStyle(TextButtonStyle())
                    .screenMargin()
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("home.collectionsRail")
        }
    }

    private func label(for entry: CuratedCollectionEntry) -> some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            if let first = entry.matches.first, let asset = Illustration.recipe(first.recipe) {
                Color.clear
                    .aspectRatio(HomeFeaturedCollection.photoAspect, contentMode: .fit)
                    .overlay {
                        Image(asset)
                            .resizable()
                            .scaledToFit()
                            .padding(Space.s4)
                            .objectShadow()
                    }
                    .cardSurface()
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Space.s1) {
                Kicker(String(appLocalized: "Koleksiyon"))
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Text(verbatim: entry.collection.displayTitle)
                        .typeStyle(.rowTitle)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: Space.s2)
                    Text("\(entry.matches.count) tarif")
                        .typeStyle(.meta)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .screenMargin()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - ⑨ Link row

/// Ruled text row with a chevron; optional quiet count ("Tarif defterim 4").
private struct HomeLinkRow: View {
    let title: String
    var count: Int = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Space.s2) {
                Text(verbatim: title)
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                Spacer(minLength: Space.s2)
                if count > 0 {
                    Text(verbatim: "\(count)")
                        .typeStyle(.numeralS)
                        .foregroundStyle(Color.inkSoft)
                }
                Image(systemName: "chevron.right")
                    .imageScale(.small)
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, Theme.rowPadding)
            .frame(minHeight: Theme.minRowHeight)
            Rule(.hair)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
