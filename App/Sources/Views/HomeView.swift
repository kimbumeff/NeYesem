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
    @State private var screenWidth: CGFloat = 0

    /// Cookable rows under the masthead (spec ⑤: at most 4).
    private static let cookListLimit = 4
    /// Cookable rows on the iPad right page (home.md "iPad": 8 rows).
    private static let spreadCookListLimit = 8

    private var isSpread: Bool {
        SpreadLayout.isSpread(sizeClass: horizontalSizeClass, width: screenWidth)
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
                    .accessibilityLabel("Profil ve tercihler")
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
        let hour = Calendar.current.component(.hour, from: Date.now)
        let slot = MealSlot(hour: hour)
        return Masthead(kicker: HomeMastheadText.kicker(for: Date.now, slot: slot), trailing: { EmptyView() }) {
            mastheadContent(slot: slot, hour: hour)
        }
        .screenMargin()
    }

    @ViewBuilder
    private func mastheadContent(slot: MealSlot, hour: Int) -> some View {
        if store.inventory.isEmpty {
            HomeEmptyPlate(
                title: String(localized: "Dolabın henüz boş"),
                message: String(localized: "Elindekileri ekle, ne pişireceğini hemen gösterelim."),
                actionTitle: String(localized: "Dolabını doldur"),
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
        let featured = HeroRecipePicker.pick(cookable: store.cookableNow, oneAway: oneAwayMatches, hour: hour)
        let spokenLabel = String(localized: "\(ready) tarif şimdi hazır, \(oneAwayMatches.count) tarif bir malzeme uzakta")
        if let featured {
            VStack(alignment: .leading, spacing: Space.s4) {
                heroLink(featured: featured, slot: slot)
                    .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: store.cookableNow.count)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(spokenLabel)
                    .accessibilityValue(Text("Öneri: \(featured.recipe.title)"))
                    .accessibilityIdentifier("home_cta")
                    .contextMenu { heroMenu(featured) }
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
                    title: String(localized: "Tercihlerinle uygun tarif kalmadı"),
                    message: String(localized: "Alerji ve sevmediklerin tüm tarifleri eledi. Profil'den tercihlerini gözden geçirmeyi dene."),
                    actionTitle: String(localized: "Tercihlerini gözden geçir")
                )
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityElement(children: .combine)
            .accessibilityLabel(spokenLabel)
            .accessibilityIdentifier("home_cta")
        }
    }

    /// Cookable hero opens the recipe; a one-away hero opens Tarifler in "1 Malzeme Al".
    @ViewBuilder
    private func heroLink(featured: RecipeMatch, slot: MealSlot) -> some View {
        let leadIn = featured.tier == .canCookNow
            ? HomeMastheadText.leadIn(for: slot)
            : String(localized: "Bir malzemeyle")
        if featured.tier == .canCookNow {
            NavigationLink(value: featured.recipe) {
                HomeMastheadDish(match: featured, leadIn: leadIn)
            }
            .buttonStyle(PressableRowStyle())
        } else {
            Button(action: onShowRecipes) {
                HomeMastheadDish(match: featured, leadIn: leadIn)
            }
            .buttonStyle(PressableRowStyle())
        }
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
            item: GrowthLinks.recipe(id: match.recipe.id),
            subject: Text(match.recipe.title),
            message: Text(RecipeShareRenderer.message(for: match.recipe))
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
                    Rule(.hair)
                }
            }
            .screenMargin()
        }
    }

    // MARK: ⑥ Index

    private var categoryIndex: some View {
        let counts = Dictionary(grouping: store.safeMatches, by: { $0.recipe.category }).mapValues(\.count)
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader(String(localized: "Kategoriler"))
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
                HomeLinkRow(title: String(localized: "Tarif defterim"), count: store.preferences.favoriteRecipeIds.count)
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityIdentifier("home_favorites")
            if flags.isChefChatEnabled {
                NavigationLink {
                    ChefChatView()
                } label: {
                    HomeLinkRow(title: String(localized: "Şefe sor"))
                }
                .buttonStyle(PressableRowStyle())
                .accessibilityIdentifier("home_chef_chat")
            }
            NavigationLink {
                KitchenGuideHub(remoteJSON: flags.curatedCollectionsJSON)
            } label: {
                HomeLinkRow(title: String(localized: "Mutfak rehberi"))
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

    static func mealWord(for slot: MealSlot) -> String {
        switch slot {
        case .breakfast: return String(localized: "Sabah")
        case .lunch: return String(localized: "Öğle")
        case .dinner: return String(localized: "Akşam")
        case .lateNight: return String(localized: "Gece")
        }
    }

    static func leadIn(for slot: MealSlot) -> String {
        switch slot {
        case .breakfast: return String(localized: "Bu sabah")
        case .lunch: return String(localized: "Öğlene")
        case .dinner: return String(localized: "Bu akşam")
        case .lateNight: return String(localized: "Gece için")
        }
    }

    /// "20 dk · 2 kişi · kolay"
    static func facts(for recipe: Recipe) -> String {
        let servingCount: Int = recipe.servings
        let minutes: Int = recipe.cookingTimeMinutes
        let servings: String = String(localized: "\(servingCount) kişi")
        let difficulty: String = recipe.difficulty.displayName.localizedKey.lowercased(with: AppLocale.locale)
        return String(localized: "\(minutes) dk · \(servings) · \(difficulty)")
    }
}

// MARK: - Masthead pieces

/// The hero plate: a `Plate.hero` circle whose trailing part bleeds past the screen edge.
/// Only `visibleFraction` of the diameter takes layout space; the rest overflows to the right.
private struct HomeHeroPlate: View {
    let plate: PlateImage

    static let diameterFraction: CGFloat = 0.58
    static let visibleFraction: CGFloat = 0.78
    static let maxDiameter: CGFloat = 360

    static func diameter(for containerWidth: CGFloat) -> CGFloat {
        min(containerWidth * diameterFraction, maxDiameter)
    }

    var body: some View {
        plate
            .containerRelativeFrame(.horizontal) { width, _ in HomeHeroPlate.diameter(for: width) }
            .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in
                HomeHeroPlate.diameter(for: width) * HomeHeroPlate.visibleFraction
            }
            .accessibilityHidden(true)
    }
}

/// Lead-in + dish title + MatchMark beside the bleeding plate, then facts and "Tarife bak →".
private struct HomeMastheadDish: View {
    let match: RecipeMatch
    let leadIn: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPlateVisible = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            if dynamicTypeSize.isAccessibilitySize {
                plate
                    .frame(maxWidth: .infinity, alignment: .trailing)
                titleColumn
            } else {
                HStack(alignment: .top, spacing: Space.s3) {
                    titleColumn
                        .frame(maxWidth: .infinity, alignment: .leading)
                    plate
                }
            }
            Text(HomeMastheadText.facts(for: match.recipe))
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Label {
                Text("Tarife bak")
            } icon: {
                Image(systemName: "arrow.right")
            }
            .labelStyle(HomeTrailingIconLabelStyle())
            .typeStyle(.button)
            .foregroundStyle(Color.ink)
            .frame(minHeight: Theme.minHit)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var plate: some View {
        HomeHeroPlate(plate: PlateImage(recipe: match.recipe, size: .hero))
            .opacity(isPlateVisible ? 1 : 0)
            .onAppear {
                withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) {
                    isPlateVisible = true
                }
            }
    }

    private var titleColumn: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(verbatim: leadIn)
                .typeStyle(.lede)
                .foregroundStyle(Color.inkSoft)
            Text(verbatim: match.recipe.title)
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            MatchMark(match: match, style: .large)
                .padding(.top, Space.s1)
        }
    }
}

/// Empty plate masthead (empty pantry): ring plate bleeding right, two lines, one coral action.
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
        HStack(alignment: .top, spacing: Space.s3) {
            VStack(alignment: .leading, spacing: Space.s2) {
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
            HomeHeroPlate(plate: PlateImage(assetName: nil, title: "", size: .hero))
        }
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

/// "Dolabında bekleyenler": perishables on paper as ingredient plates, soonest to spoil first.
private struct HomeCounterShelf: View {
    @Environment(KitchenStore.self) private var store
    let onShowAll: () -> Void

    var body: some View {
        let items = store.waitingItems.sorted { lhs, rhs in
            (store.daysLeft(lhs) ?? Int.max) < (store.daysLeft(rhs) ?? Int.max)
        }
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: Space.s3) {
                SectionHeader(
                    String(localized: "Dolabında bekleyenler"),
                    actionTitle: String(localized: "Tümü"),
                    action: onShowAll
                )
                .screenMargin()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Space.s5) {
                        ForEach(items) { item in
                            HomeShelfItem(item: item, daysLeft: store.daysLeft(item))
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

    static let width: CGFloat = 64

    var body: some View {
        VStack(spacing: Space.s1) {
            PlateImage(ingredient: item.normalizedName, size: .s)
            Text(verbatim: item.displayName)
                .typeStyle(.meta)
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            if let freshness {
                Text(verbatim: freshness.text)
                    .typeStyle(.numeralS)
                    .foregroundStyle(freshness.color)
                    .lineLimit(1)
            }
        }
        .frame(width: HomeShelfItem.width)
        .accessibilityElement(children: .combine)
    }

    /// "yarın" / "2 gün" in mustard, "bugün" / "geçti" in coral, later days quiet.
    private var freshness: (text: String, color: Color)? {
        guard let daysLeft else { return nil }
        switch daysLeft {
        case ..<0: return (String(localized: "geçti"), Color.accent)
        case 0: return (String(localized: "bugün"), Color.accent)
        case 1: return (String(localized: "yarın"), Color.mustard)
        case 2: return (String(localized: "\(daysLeft) gün"), Color.mustard)
        default: return (String(localized: "\(daysLeft) gün"), Color.inkSoft)
        }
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
                Text("Dolabındakilerle yapabileceklerin")
                    .typeStyle(.title2)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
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
            SectionHeader(String(localized: "Bu hafta"), variant: .inline)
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
            return String(localized: "Haftanın menüsü daha yok.")
        }
        return String(localized: "\(plan.days.count) günlük menün hazır · \(plan.recipeIds.count) öğün")
    }

    private var actionTitle: String {
        hasPlan ? String(localized: "Menüyü aç") : String(localized: "Dolabına göre bir dakikada çıkaralım.")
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
                            .scaledToFill()
                    }
                    .clipped()
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Space.s1) {
                Kicker(String(localized: "Koleksiyon"))
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Text(verbatim: entry.collection.title)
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
