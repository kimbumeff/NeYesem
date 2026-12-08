import NeYesemCore
import SwiftUI

enum DiscoveryMode: String, CaseIterable, Identifiable {
    case canCookNow, oneMissing, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .canCookNow: return String(localized: "Dolabımdakilerle")
        case .oneMissing: return String(localized: "1 Malzeme Al")
        case .all: return String(localized: "Tüm Tarifler")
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
}

/// One category section of the recipe list.
struct RecipeGroup: Identifiable {
    let category: RecipeCategory
    let matches: [RecipeMatch]
    var id: RecipeCategory { category }
}

struct RecipeBrowserView: View {
    @Environment(KitchenStore.self) private var store
    @State private var isChefPresented = false
    @State private var isFilterSheetPresented = false
    /// Owned by RootView so the Home CTA can open the right view.
    @Binding var mode: DiscoveryMode
    /// The search field text after a short pause (see `DebouncedRecipeSearch`). The raw text lives
    /// in that modifier, so a keystroke does not re-run this body or the filtering below.
    @State private var appliedSearch = ""
    @State private var filters = DiscoveryFilters.empty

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
        let base = RecipeFilter(
            searchText: trimmedSearch,
            excludeAllergens: false,
            excludeDisliked: filters.excludeDisliked
        ).apply(store.safeMatches, preferences: store.preferences)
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
            let title = TextSearch.fold(match.recipe.title)
            if title.hasPrefix(query) { return 0 }
            if title.contains(query) { return 1 }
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
                controlsSection
                if !filters.isEmpty || isSearching {
                    activeFiltersSection(count: found.count)
                }
                if found.isEmpty {
                    emptyState
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("discovery_empty")
                } else if isSearching {
                    searchSection(searchSorted(found))
                } else {
                    if filters.regions.isEmpty {
                        regionSection(found)
                    }
                    ForEach(grouped(found)) { group in
                        categorySection(group)
                    }
                }
                if !found.isEmpty, !store.preferences.allergies.isEmpty {
                    Section {
                        EmptyView()
                    } footer: {
                        Text("Alerjenlerini içeren tarifler gizlendi.")
                    }
                }
            }
            .listSectionSpacing(18)
            .readableContentWidth()
            .paperBackground()
            .animation(.easeOut(duration: 0.25), value: mode)
            .animation(.easeOut(duration: 0.25), value: filters)
            .sensoryFeedback(.selection, trigger: mode)
            .sensoryFeedback(.selection, trigger: filters.categories)
            .navigationTitle("Tarifler")
            .modifier(DebouncedRecipeSearch(appliedText: $appliedSearch))
            .autocorrectionDisabled()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { chefButton }
                ToolbarItem(placement: .topBarTrailing) { filterButton }
            }
            .sheet(isPresented: $isChefPresented) { ChefView() }
            .sheet(isPresented: $isFilterSheetPresented) {
                RecipeFilterSheet(filters: $filters, resultCount: found.count)
            }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0, source: "browse") }
        }
    }

    // MARK: Sections

    private var controlsSection: some View {
        Section {
            Picker("Görünüm", selection: $mode) {
                ForEach(DiscoveryMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("discovery_mode")
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            categoryChips
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 0, trailing: 0))
        }
    }

    /// Horizontal colourful chips that filter by one category ("Tümü" clears).
    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    filters.categories = []
                } label: {
                    CategoryChip(title: String(localized: "Tümü"), emoji: "🍽️", tint: .tomato,
                                 gradient: Theme.tomatoGradient, isSelected: filters.categories.isEmpty,
                                 emojiSize: 20)
                }
                .buttonStyle(PressableCardStyle())
                ForEach(RecipeCategory.allCases, id: \.self) { item in
                    let isSelected = filters.categories == [item]
                    Button {
                        filters.categories = isSelected ? [] : [item]
                    } label: {
                        CategoryChip(title: item.displayName.localizedKey, emoji: item.emoji, tint: item.tint,
                                     gradient: item.gradient, isSelected: isSelected, emojiSize: 20)
                    }
                    .buttonStyle(PressableCardStyle())
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
        }
    }

    /// "12 tarif · 3 filtre  [Temizle]" while searching or filtering.
    private func activeFiltersSection(count: Int) -> some View {
        Section {
            HStack(spacing: 10) {
                Image(systemName: isSearching ? "magnifyingglass" : "line.3.horizontal.decrease")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.tomato)
                    .accessibilityHidden(true)
                Text(summaryText(count: count))
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .monospacedDigit()
                    .accessibilityIdentifier("discovery_result_count")
                Spacer(minLength: 0)
                if !filters.isEmpty {
                    Button("Temizle", action: clearFilters)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(Color.tomato)
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("discovery_clear_filters")
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
        }
    }

    private func summaryText(count: Int) -> String {
        let filterCount: Int = filters.activeCount
        return filterCount == 0
            ? String(localized: "\(count) tarif")
            : String(localized: "\(count) tarif · \(filterCount) filtre")
    }

    private func searchSection(_ matches: [RecipeMatch]) -> some View {
        Section {
            ForEach(matches) { match in
                NavigationLink(value: match.recipe) {
                    RecipeRow(match: match, thumbnailSize: 72)
                }
                .listRowBackground(Color.card)
                .listRowSeparatorTint(Color.rule)
            }
        } header: {
            Text("Arama sonuçları")
                .font(.display(20))
                .foregroundStyle(Color.ink)
                .textCase(nil)
                .accessibilityAddTraits(.isHeader)
        }
    }

    /// "Yöresel" carousel: regions that have recipes in the current results.
    @ViewBuilder
    private func regionSection(_ results: [RecipeMatch]) -> some View {
        let counts = Dictionary(grouping: results.compactMap(\.recipe.region)) { $0 }.mapValues(\.count)
        let regions = CuisineRegion.regional.filter { (counts[$0] ?? 0) > 0 }
        if !regions.isEmpty {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(regions, id: \.self) { region in
                            Button {
                                filters.regions = [region]
                            } label: {
                                RegionTile(region: region, count: counts[region] ?? 0)
                            }
                            .buttonStyle(PressableCardStyle())
                            .accessibilityIdentifier("region_\(region.rawValue)")
                            .railScrollTransition()
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
                .scrollTargetBehavior(.viewAligned)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: -6, leading: 0, bottom: -6, trailing: 0))
            } header: {
                HStack(spacing: 10) {
                    Text("🗺️")
                        .font(.system(size: 18))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.olive.opacity(0.18)))
                        .accessibilityHidden(true)
                    Text("Yöresel")
                        .font(.display(20))
                        .foregroundStyle(Color.ink)
                    Spacer()
                }
                .textCase(nil)
                .padding(.leading, -4)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private func categorySection(_ group: RecipeGroup) -> some View {
        Section {
            ForEach(group.matches) { match in
                NavigationLink(value: match.recipe) {
                    RecipeRow(match: match, thumbnailSize: 72)
                }
                .listRowBackground(Color.card)
                .listRowSeparatorTint(Color.rule)
            }
        } header: {
            CategorySectionHeader(category: group.category, count: group.matches.count)
        }
    }

    private var chefButton: some View {
        Button {
            isChefPresented = true
        } label: {
            Label("AI Şef", systemImage: "wand.and.stars")
                .labelStyle(.titleAndIcon)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    LinearGradient(colors: [Color.plum, Color.tomato], startPoint: .leading, endPoint: .trailing),
                    in: Capsule()
                )
        }
        .accessibilityIdentifier("open_chef")
        .accessibilityHint("Dolabındakilerle sana özel bir tarif oluşturur")
    }

    private var filterButton: some View {
        let count = filters.activeCount
        return Button {
            isFilterSheetPresented = true
        } label: {
            Image(systemName: count > 0
                  ? "line.3.horizontal.decrease.circle.fill"
                  : "line.3.horizontal.decrease.circle")
                .font(.system(size: 20))
                .foregroundStyle(count > 0 ? Color.tomato : Color.ink)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        Text("\(count)")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color.white)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Color.tomato, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.paper, lineWidth: 1.5))
                            .offset(x: -2, y: 4)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
        }
        .accessibilityLabel("Filtreler")
        .accessibilityValue(count > 0 ? String(localized: "\(count) filtre etkin") : String(localized: "Filtre yok"))
        .accessibilityIdentifier("filter_button")
    }

    @ViewBuilder
    private var emptyState: some View {
        if isSearching || !filters.isEmpty {
            EmptyStateView(
                symbol: "magnifyingglass",
                title: String(localized: "Sonuç yok"),
                message: mode == .all
                    ? String(localized: "Filtreleri gevşetmeyi ya da başka bir kelime aramayı dene.")
                    : String(localized: "\"\(mode.title)\" görünümünde eşleşen tarif yok. Tüm tariflerde aramayı dene."),
                actionTitle: noResultsAction?.title,
                action: noResultsAction?.action,
                tint: .saffron
            )
        } else {
            switch mode {
            case .canCookNow:
                EmptyStateView(
                    symbol: "refrigerator",
                    title: String(localized: "Şimdilik tarif yok"),
                    message: store.inventory.isEmpty
                        ? String(localized: "Dolabına malzeme ekledikçe burada hemen yapabileceğin tarifler çıkacak.")
                        : String(localized: "Tüm malzemeleri dolabında olan bir tarif bulamadık. \"1 Malzeme Al\" sekmesine bak."),
                    actionTitle: String(localized: "1 Malzeme Al"),
                    action: { mode = .oneMissing },
                    tint: .olive
                )
            case .oneMissing, .all:
                EmptyStateView(
                    symbol: "magnifyingglass",
                    title: String(localized: "Sonuç yok"),
                    message: String(localized: "Bu görünümde gösterecek tarif yok."),
                    tint: .saffron
                )
            }
        }
    }

    /// What the "Sonuç yok" state offers: widen the mode first, then drop the filters.
    private var noResultsAction: (title: String, action: () -> Void)? {
        if mode != .all {
            return (title: String(localized: "Tüm tariflerde ara"), action: { mode = .all })
        }
        if !filters.isEmpty {
            return (title: String(localized: "Filtreleri temizle"), action: clearFilters)
        }
        return nil
    }

    private func clearFilters() {
        filters = .empty
    }
}

/// "🍳 Kahvaltı · 3" with the emoji on a soft disc of the category colour.
private struct CategorySectionHeader: View {
    let category: RecipeCategory
    let count: Int

    var body: some View {
        HStack(spacing: 10) {
            Text(category.emoji)
                .font(.system(size: 22))
                .frame(width: 38, height: 38)
                .background(Circle().fill(category.tintLight.opacity(0.35)))
                .accessibilityHidden(true)
            Text(category.displayName.localizedKey)
                .font(.display(20))
                .foregroundStyle(Color.ink)
            Text("\(count)")
                .font(.system(.caption, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Color.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(category.tint, in: Capsule())
            Spacer()
        }
        .textCase(nil)
        .padding(.leading, -4)
        .padding(.bottom, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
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
