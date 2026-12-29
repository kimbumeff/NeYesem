import NeYesemCore
import SwiftUI

enum DiscoveryMode: String, CaseIterable, Identifiable {
    case canCookNow, oneMissing, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .canCookNow: return String(appLocalized: "Dolabımdakilerle")
        case .oneMissing: return String(appLocalized: "1 Malzeme Al")
        case .all: return String(appLocalized: "Tüm Tarifler")
        }
    }

    func includes(_ match: RecipeMatch) -> Bool {
        switch self {
        case .canCookNow: return match.tier == .canCookNow
        case .oneMissing: return match.tier == .oneMissing
        case .all: return true
        }
    }

    /// Order inside one category: what you can cook first, or alphabetical for the full catalog.
    func areInIncreasingOrder(_ lhs: RecipeMatch, _ rhs: RecipeMatch) -> Bool {
        switch self {
        case .canCookNow: return RecipeOrdering.byAvailability(lhs, rhs)
        case .oneMissing: return RecipeOrdering.byScore(lhs, rhs)
        case .all: return RecipeOrdering.byTitle(lhs, rhs)
        }
    }

    /// What each row's fact line adds in this mode (recipes.md "Mod farkları").
    var rowDetail: RecipeRowDetail {
        switch self {
        case .canCookNow: return .standard
        case .oneMissing: return .missingName
        case .all: return .missingCount
        }
    }
}

/// One category section of the recipe list.
struct RecipeGroup: Identifiable {
    let category: RecipeCategory
    let matches: [RecipeMatch]
    var id: RecipeCategory { category }
}

/// "Tarifler" (docs/design/screens/recipes.md): system search + segmented mode, a result phrase,
/// filter words, then recipe cards grouped under sticky category headers.
struct RecipeBrowserView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isChefPresented = false
    @State private var isFilterSheetPresented = false
    /// Owned by RootView so the Home CTA can open the right view.
    @Binding var mode: DiscoveryMode
    /// The search field text after a short pause (see `DebouncedRecipeSearch`). The raw text lives
    /// in that modifier, so a keystroke does not re-run this body or the filtering below.
    @State private var appliedSearch = ""
    @State private var filters = DiscoveryFilters.empty
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var screenWidth: CGFloat = 0

    /// iPad: recipe rows in two columns.
    private var isSpread: Bool {
        !dynamicTypeSize.isAccessibilitySize
            && SpreadLayout.isSpread(sizeClass: horizontalSizeClass, width: screenWidth)
    }

    private var trimmedSearch: String {
        appliedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool { !trimmedSearch.isEmpty }

    /// Safe recipes that pass the search text and every filter, in the current mode.
    private func results(for filters: DiscoveryFilters) -> [RecipeMatch] {
        let search = filters.search
        // RecipeFilter keeps dislike filtering and the Turkish-insensitive text search
        // (title and ingredient names); RecipeSearchFilter adds the catalog metadata.
        // `store.safeMatches` is already allergy-filtered and cached, so the allergy scan is not
        // repeated here (same result: RecipeFilter is a pure, order-preserving conjunction).
        // Search reaches every recipe (cooking for guests); allergen conflicts are marked on the
        // row instead of hidden. Browsing without a query keeps them out.
        let pool = isSearching ? store.rankedMatches : store.safeMatches
        let base = RecipeFilter(
            searchText: trimmedSearch,
            excludeAllergens: false,
            excludeDisliked: filters.excludeDisliked
        ).apply(pool, preferences: store.preferences)
        return base.filter { match in
            search.accepts(match.recipe)
                && (!search.onlyCookable || match.tier == .canCookNow)
                && mode.includes(match)
                && (!filters.onlyFavorites || store.isFavorite(match.recipe))
        }
    }

    /// Results grouped by category (catalog order), each sorted for the current mode.
    private func grouped(_ results: [RecipeMatch]) -> [RecipeGroup] {
        let buckets = Dictionary(grouping: results) { $0.recipe.category }
        return RecipeCategory.allCases.compactMap { category in
            guard let matches = buckets[category], !matches.isEmpty else { return nil }
            return RecipeGroup(category: category, matches: matches.sorted(by: mode.areInIncreasingOrder))
        }
    }

    /// Search results: titles that match first (those starting with the query before the rest),
    /// then recipes found through an ingredient; ties use the mode's order.
    private func searchSorted(_ results: [RecipeMatch]) -> [RecipeMatch] {
        let query = TextSearch.fold(trimmedSearch)
        func rank(_ match: RecipeMatch) -> Int {
            let titles = Set([match.recipe.title, match.recipe.displayTitle].map(TextSearch.fold))
            if titles.contains(where: { $0.hasPrefix(query) }) { return 0 }
            if titles.contains(where: { $0.contains(query) }) { return 1 }
            return 2
        }
        // Fold each title once, not inside the comparator.
        let keyed = results.map { (match: $0, rank: rank($0)) }
        return keyed.sorted { lhs, rhs in
            lhs.rank == rhs.rank ? mode.areInIncreasingOrder(lhs.match, rhs.match) : lhs.rank < rhs.rank
        }
        .map { $0.match }
    }

    var body: some View {
        let found = results(for: filters)
        NavigationStack {
            List {
                controlsSection(found)
                if found.isEmpty {
                    emptyState
                        .modifier(BrowserRowInsets())
                        .listRowSeparator(.hidden)
                        .accessibilityIdentifier("discovery_empty")
                } else if isSearching {
                    searchSection(searchSorted(found))
                } else {
                    ForEach(grouped(found)) { group in
                        categorySection(group)
                    }
                }
                if !found.isEmpty, !isSearching, !store.preferences.allergies.isEmpty {
                    allergyFootnote
                }
            }
            .listStyle(.plain)
            .readableContentWidth(SpreadLayout.contentWidth(isSpread: isSpread))
            .readsWidth($screenWidth)
            .paperBackground()
            .motion(.appear, value: mode)
            .motion(.appear, value: filters)
            .sensoryFeedback(.selection, trigger: mode)
            .sensoryFeedback(.selection, trigger: filters.categories)
            .navigationTitle("Tarifler")
            .modifier(DebouncedRecipeSearch(appliedText: $appliedSearch))
            .autocorrectionDisabled()
            .toolbar {
                // The regular-width tab strip competes with trailing toolbar buttons.
                if horizontalSizeClass == .regular {
                    ToolbarItem(placement: .topBarLeading) { chefButton }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    libraryButton
                    if horizontalSizeClass != .regular { chefButton }
                    filterButton
                }
            }
            .sheet(isPresented: $isChefPresented) { ChefView() }
            .sheet(isPresented: $isFilterSheetPresented) {
                RecipeFilterSheet(filters: $filters, resultCount: found.count)
            }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0, source: "browse") }
        }
    }

    // MARK: Controls

    /// ② mode, ③ result phrase, ④ filter words (hidden while searching).
    private func controlsSection(_ found: [RecipeMatch]) -> some View {
        Section {
            modePicker
                .modifier(BrowserRowInsets(top: Space.s2, bottom: Space.s2))
            summaryRow(count: found.count)
                .modifier(BrowserRowInsets())
            if !isSearching {
                FilterWordBar(words: categoryWords)
                    .contentMargins(.horizontal, Theme.screenMargin, for: .scrollContent)
                    .modifier(BrowserRowInsets(horizontal: 0))
                if mode == .all, filters.regions.isEmpty {
                    regionWordRow(found)
                }
            }
        }
        .listRowSeparator(.hidden)
        .listSectionSeparator(.hidden)
    }

    /// v3 segments (they stack vertically at accessibility sizes).
    private var modePicker: some View {
        ChoiceSegments(selection: $mode, identifier: "discovery_mode") { $0.title }
    }

    /// "12 tarif · elindekiyle" / "17 tarif · 2 filtre  Temizle".
    private func summaryRow(count: Int) -> some View {
        AdaptiveStack(verticalAlignment: .firstTextBaseline, spacing: Space.s2) {
            Text(verbatim: summaryText(count: count))
                .typeStyle(.meta)
                .fontWeight(.semibold)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .countTransition(value: count)
                .accessibilityIdentifier("discovery_result_count")
            if !filters.isEmpty {
                Button("Temizle", action: clearFilters)
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("discovery_clear_filters")
            }
        }
        .frame(minHeight: filters.isEmpty ? Space.s8 : Theme.minHit)
    }

    private func summaryText(count: Int) -> String {
        let filterCount: Int = filters.activeCount
        if filterCount > 0 {
            return String(appLocalized: "\(count) tarif · \(filterCount) filtre")
        }
        if isSearching { return String(appLocalized: "\(count) tarif") }
        switch mode {
        case .canCookNow: return String(appLocalized: "\(count) tarif · elindekiyle")
        case .oneMissing: return String(appLocalized: "\(count) tarif · bir malzemeyle")
        case .all: return String(appLocalized: "\(count) tarif")
        }
    }

    /// "Tümü" + one word per category; one category at a time, tapping it again clears it.
    private var categoryWords: [FilterWord] {
        let all = FilterWord(
            id: "discovery_category_all",
            title: String(appLocalized: "Tümü"),
            isSelected: filters.categories.isEmpty
        ) {
            filters.categories = []
        }
        let categories = RecipeCategory.allCases.map { (category: RecipeCategory) -> FilterWord in
            let isSelected = filters.categories == [category]
            return FilterWord(
                id: "discovery_category_\(category.rawValue)",
                title: category.displayName.localizedKey,
                isSelected: isSelected
            ) {
                filters.categories = isSelected ? [] : [category]
            }
        }
        return [all] + categories
    }

    /// "Yöre  Ege  Karadeniz …": regions that have recipes in the current results (replaces the
    /// v1 "Yöresel" carousel). Only in "Tüm Tarifler" while no region is filtered.
    @ViewBuilder
    private func regionWordRow(_ results: [RecipeMatch]) -> some View {
        let counts = Dictionary(grouping: results.compactMap(\.recipe.region)) { $0 }.mapValues(\.count)
        let regions = CuisineRegion.regional.filter { (counts[$0] ?? 0) > 0 }
        if !regions.isEmpty {
            FilterWordBar(
                words: regions.map { region in
                    FilterWord(id: "region_\(region.rawValue)", title: region.displayName.localizedKey, isSelected: false) {
                        filters.regions = [region]
                    }
                },
                label: String(appLocalized: "Yöre")
            )
            .contentMargins(.horizontal, Theme.screenMargin, for: .scrollContent)
            .modifier(BrowserRowInsets(horizontal: 0))
        }
    }

    // MARK: Lists

    private func searchSection(_ matches: [RecipeMatch]) -> some View {
        Section {
            recipeRows(matches)
        } header: {
            BrowserIndexHeader(title: String(appLocalized: "Arama sonuçları"), count: matches.count, tint: .inkSoft)
        }
    }

    private func categorySection(_ group: RecipeGroup) -> some View {
        Section {
            recipeRows(group.matches)
        } header: {
            BrowserIndexHeader(
                title: group.category.displayName.localizedKey,
                count: group.matches.count,
                tint: group.category.tint
            )
        }
    }

    /// One row per recipe, or two recipes per row on iPad.
    @ViewBuilder
    private func recipeRows(_ matches: [RecipeMatch]) -> some View {
        if isSpread {
            ForEach(RecipePair.pairs(matches)) { pair in
                recipePairRow(pair)
            }
        } else {
            ForEach(matches) { match in
                recipeLink(match)
            }
        }
    }

    /// Two links side by side in one list row. Each link has its own button style so the row
    /// is not one tap target; favourites stay in each link's context menu (no row swipe).
    private func recipePairRow(_ pair: RecipePair) -> some View {
        HStack(alignment: .top, spacing: Theme.spreadGutter) {
            pairedLink(pair.first)
            if let second = pair.second {
                pairedLink(second)
            } else {
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: 0)
                    .accessibilityHidden(true)
            }
        }
        .modifier(BrowserRowInsets())
        .listRowSeparator(.hidden)
    }

    private func pairedLink(_ match: RecipeMatch) -> some View {
        NavigationLink(value: match.recipe) {
            RuledRecipeRow(match: match, detail: mode.rowDetail, allergenWarning: conflicts(match))
        }
        .buttonStyle(PressableRowStyle())
        .frame(maxWidth: .infinity, alignment: .leading)
        .contextMenu { favoriteButton(match) }
    }

    /// The user's allergens in this recipe; only search results can contain such recipes.
    private func conflicts(_ match: RecipeMatch) -> Set<Allergen> {
        guard isSearching, !store.preferences.allergies.isEmpty else { return [] }
        return AllergyGuard.allergens(in: match.recipe).intersection(store.preferences.allergies)
    }

    private func favoriteButton(_ match: RecipeMatch) -> some View {
        let isFavorite = store.isFavorite(match.recipe)
        return Button {
            store.toggleFavorite(match.recipe)
        } label: {
            Label(isFavorite ? LocalizedStringKey("Favorilerden çıkar") : LocalizedStringKey("Favorilere ekle"),
                  systemImage: isFavorite ? "heart.slash" : "heart")
        }
    }

    private func recipeLink(_ match: RecipeMatch) -> some View {
        let isFavorite = store.isFavorite(match.recipe)
        return NavigationLink(value: match.recipe) {
            RuledRecipeRow(match: match, detail: mode.rowDetail, allergenWarning: conflicts(match))
        }
        .modifier(BrowserRowInsets())
        .listRowSeparator(.hidden)
        .swipeActions(edge: .trailing) {
            Button {
                store.toggleFavorite(match.recipe)
            } label: {
                Label(isFavorite ? LocalizedStringKey("Favorilerden çıkar") : LocalizedStringKey("Favorilere ekle"),
                      systemImage: isFavorite ? "heart.slash" : "heart")
            }
            .tint(Color.ink)
        }
        .contextMenu {
            Button {
                store.toggleFavorite(match.recipe)
            } label: {
                Label(isFavorite ? LocalizedStringKey("Favorilerden çıkar") : LocalizedStringKey("Favorilere ekle"),
                      systemImage: isFavorite ? "heart.slash" : "heart")
            }
        }
    }

    private var allergyFootnote: some View {
        Text("Alerjenlerini içeren tarifler gizlendi.")
            .typeStyle(.footnote)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .modifier(BrowserRowInsets(top: Space.s4, bottom: Space.s8))
            .listRowSeparator(.hidden)
    }

    // MARK: Toolbar

    private var libraryButton: some View {
        NavigationLink {
            FavoritesView()
        } label: {
            Image(systemName: "book")
        }
        .buttonStyle(IconButtonStyle())
        .accessibilityLabel("Tarif Defterim")
        .accessibilityIdentifier("recipes_library")
    }

    private var chefButton: some View {
        Group {
            if horizontalSizeClass == .regular {
                // The iPad tab strip reserves only one icon slot at this edge.
                Button { isChefPresented = true } label: {
                    Image(systemName: "sparkles")
                        .foregroundStyle(Color.cobalt)
                }
                .buttonStyle(IconButtonStyle())
                .accessibilityLabel("AI Şef")
                .help("AI Şef")
            } else {
                Button("AI Şef") { isChefPresented = true }
                    .buttonStyle(TextButtonStyle())
            }
        }
        .accessibilityIdentifier("open_chef")
        .accessibilityHint("Dolabındakilerle sana özel bir tarif oluşturur")
    }

    private var filterButton: some View {
        let count = filters.activeCount
        return Button {
            isFilterSheetPresented = true
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                Image(systemName: "line.3.horizontal.decrease")
                if count > 0 {
                    Text(verbatim: "\(count)")
                        .typeStyle(.numeralS)
                        .foregroundStyle(Color.cobalt)
                }
            }
        }
        .buttonStyle(IconButtonStyle())
        .accessibilityLabel("Filtreler")
        .accessibilityValue(count > 0 ? String(appLocalized: "\(count) filtre etkin") : String(appLocalized: "Filtre yok"))
        .accessibilityIdentifier("filter_button")
    }

    // MARK: Empty

    @ViewBuilder
    private var emptyState: some View {
        if isSearching || !filters.isEmpty {
            RecipeEmptyBlock(
                title: String(appLocalized: "Sonuç yok"),
                message: mode == .all
                    ? String(appLocalized: "Filtreleri gevşetmeyi ya da başka bir kelime aramayı dene.")
                    : String(appLocalized: "\"\(mode.title)\" görünümünde eşleşen tarif yok. Tüm tariflerde aramayı dene."),
                primary: noResultsAction
            )
        } else {
            switch mode {
            case .canCookNow:
                RecipeEmptyBlock(
                    title: String(appLocalized: "Şimdilik tarif yok"),
                    message: store.inventory.isEmpty
                        ? String(appLocalized: "Dolabına malzeme ekledikçe burada hemen yapabileceğin tarifler çıkacak.")
                        : String(appLocalized: "Tüm malzemeleri dolabında olan bir tarif bulamadık. \"1 Malzeme Al\" sekmesine bak."),
                    primary: RecipeEmptyBlock.Action(title: String(appLocalized: "1 Malzeme Al")) { mode = .oneMissing },
                    primaryStyle: .filled,
                    secondary: RecipeEmptyBlock.Action(title: String(appLocalized: "AI Şef")) { isChefPresented = true }
                )
            case .oneMissing, .all:
                RecipeEmptyBlock(
                    title: String(appLocalized: "Sonuç yok"),
                    message: String(appLocalized: "Bu görünümde gösterecek tarif yok.")
                )
            }
        }
    }

    /// What the "Sonuç yok" state offers: widen the mode first, then drop the filters.
    private var noResultsAction: RecipeEmptyBlock.Action? {
        if mode != .all {
            return RecipeEmptyBlock.Action(title: String(appLocalized: "Tüm tariflerde ara")) { mode = .all }
        }
        if !filters.isEmpty {
            return RecipeEmptyBlock.Action(title: String(appLocalized: "Filtreleri temizle"), perform: clearFilters)
        }
        return nil
    }

    private func clearFilters() {
        filters = .empty
    }
}

/// Two recipes that share one list row on iPad; the second is `nil` for an odd count.
struct RecipePair: Identifiable {
    let first: RecipeMatch
    let second: RecipeMatch?

    var id: RecipeMatch.ID { first.id }

    static func pairs(_ matches: [RecipeMatch]) -> [RecipePair] {
        stride(from: 0, to: matches.count, by: 2).map { index in
            RecipePair(
                first: matches[index],
                second: index + 1 < matches.count ? matches[index + 1] : nil
            )
        }
    }
}

/// Paper row background and screen-margin insets for the plain list.
private struct BrowserRowInsets: ViewModifier {
    var top: CGFloat = 0
    var bottom: CGFloat = 0
    var horizontal: CGFloat = Theme.screenMargin

    func body(content: Content) -> some View {
        content
            .listRowInsets(EdgeInsets(top: top, leading: horizontal, bottom: bottom, trailing: horizontal))
            .listRowBackground(Color.paper)
    }
}

/// Sticky category index with one VoiceOver header: "Kahvaltı, 5 tarif".
private struct BrowserIndexHeader: View {
    let title: String
    let count: Int
    let tint: Color

    var body: some View {
        HStack(alignment: .center, spacing: Space.s2) {
            Kicker(title, color: tint)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            BrowserDotLeader()
                .stroke(Color.ruleStrong.opacity(0.55), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0, 6]))
                .frame(minWidth: Space.s2, maxWidth: .infinity)
                .frame(height: Space.s1)
            Text(verbatim: "\(count)")
                .typeStyle(.numeralS)
                .monospacedDigit()
                .foregroundStyle(tint)
                .fixedSize()
        }
        .padding(.top, Space.s3)
        .padding(.bottom, Space.s2)
        .padding(.horizontal, Theme.screenMargin)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.paper)
        .listRowInsets(EdgeInsets())
        .textCase(nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spokenLabel))
        .accessibilityAddTraits(.isHeader)
    }

    private var spokenLabel: String {
        let contentsTitle: String = title
        let contentsCount: Int = count
        return String(appLocalized: "\(contentsTitle), \(contentsCount) tarif")
    }
}

/// Baseline dots between an index entry and its count (decorative).
private struct BrowserDotLeader: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 2, y: rect.midY))
        path.addLine(to: CGPoint(x: max(rect.minX + 2, rect.maxX - 2), y: rect.midY))
        return path
    }
}

/// Owns the raw search field text so typing only re-runs this small modifier, not
/// `RecipeBrowserView.body`. Publishes the text after a 250 ms pause (`task(id:)` cancels the
/// pending update on the next keystroke); clearing the field applies at once.
private struct DebouncedRecipeSearch: ViewModifier {
    @Binding var appliedText: String
    @State private var text = ""

    func body(content: Content) -> some View {
        content
            .searchable(text: $text,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Tarif veya malzeme ara")
            .task(id: text) {
                if !text.isEmpty {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                }
                appliedText = text
            }
    }
}
