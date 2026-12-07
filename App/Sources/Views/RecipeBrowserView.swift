import NeYesemCore
import SwiftUI

enum DiscoveryMode: String, CaseIterable, Identifiable {
    case canCookNow, oneMissing, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .canCookNow: return "Dolabımdakilerle"
        case .oneMissing: return "1 Malzeme Al"
        case .all: return "Tüm Tarifler"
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
    /// Owned by RootView so the Home CTA can open the right view.
    @Binding var mode: DiscoveryMode
    @State private var searchText = ""
    /// `searchText` after a short pause, so filtering does not run on every keystroke.
    @State private var appliedSearch = ""
    @State private var category: RecipeCategory?
    @State private var time: TimeFilter?
    @State private var tags: Set<DietaryTag> = []
    @State private var excludeDisliked = false
    @State private var onlyFavorites = false

    private var filter: RecipeFilter {
        RecipeFilter(
            category: category,
            time: time,
            tags: tags,
            searchText: appliedSearch,
            excludeAllergens: true,
            excludeDisliked: excludeDisliked
        )
    }

    private var results: [RecipeMatch] {
        filter.apply(store.rankedMatches, preferences: store.preferences)
            .filter(mode.includes)
            .filter { !onlyFavorites || store.isFavorite($0.recipe) }
    }

    /// Results grouped by category (catalog order), each sorted for the current mode.
    private func grouped(_ results: [RecipeMatch]) -> [RecipeGroup] {
        let buckets = Dictionary(grouping: results) { $0.recipe.category }
        return RecipeCategory.allCases.compactMap { category in
            guard let matches = buckets[category], !matches.isEmpty else { return nil }
            return RecipeGroup(category: category, matches: matches.sorted(by: mode.areInIncreasingOrder))
        }
    }

    private var hasActiveFilters: Bool {
        category != nil || time != nil || !tags.isEmpty || excludeDisliked || onlyFavorites
    }

    var body: some View {
        let groups = grouped(results)
        NavigationStack {
            List {
                controlsSection
                if groups.isEmpty {
                    emptyState
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(groups) { group in
                        categorySection(group)
                    }
                    if !store.preferences.allergies.isEmpty {
                        Section {
                            EmptyView()
                        } footer: {
                            Text("Alerjenlerini içeren tarifler gizlendi.")
                        }
                    }
                }
            }
            .listSectionSpacing(18)
            .paperBackground()
            .animation(.easeOut(duration: 0.25), value: mode)
            .animation(.easeOut(duration: 0.25), value: category)
            .sensoryFeedback(.selection, trigger: mode)
            .sensoryFeedback(.selection, trigger: category)
            .navigationTitle("Tarifler")
            .searchable(text: $searchText, prompt: "Tarif veya malzeme ara")
            .task(id: searchText) {
                if !searchText.isEmpty {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                }
                appliedSearch = searchText
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { chefButton }
                filterMenu
            }
            .sheet(isPresented: $isChefPresented) { ChefView() }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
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

    /// Horizontal colourful chips that filter by category ("Tümü" clears).
    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    category = nil
                } label: {
                    CategoryChip(title: "Tümü", emoji: "🍽️", tint: .tomato,
                                 gradient: Theme.tomatoGradient, isSelected: category == nil)
                }
                .buttonStyle(PressableCardStyle())
                ForEach(RecipeCategory.allCases, id: \.self) { item in
                    Button {
                        category = category == item ? nil : item
                    } label: {
                        CategoryChip(title: item.displayName, emoji: item.emoji, tint: item.tint,
                                     gradient: item.gradient, isSelected: category == item)
                    }
                    .buttonStyle(PressableCardStyle())
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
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

    @ViewBuilder
    private var emptyState: some View {
        switch mode {
        case .canCookNow:
            EmptyStateView(
                symbol: "refrigerator",
                title: "Şimdilik tarif yok",
                message: store.inventory.isEmpty
                    ? "Dolabına malzeme ekledikçe burada hemen yapabileceğin tarifler çıkacak."
                    : "Tüm malzemeleri dolabında olan bir tarif bulamadık. \"1 Malzeme Al\" sekmesine bak.",
                actionTitle: "1 Malzeme Al",
                action: { mode = .oneMissing },
                tint: .olive
            )
        case .oneMissing, .all:
            EmptyStateView(
                symbol: "magnifyingglass",
                title: "Sonuç yok",
                message: hasActiveFilters || !searchText.isEmpty
                    ? "Filtreleri gevşetmeyi ya da başka bir kelime aramayı dene."
                    : "Bu görünümde gösterecek tarif yok.",
                actionTitle: hasActiveFilters ? "Filtreleri temizle" : nil,
                action: hasActiveFilters ? clearFilters : nil,
                tint: .saffron
            )
        }
    }

    private var filterMenu: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Kategori", selection: $category) {
                    Text("Tüm kategoriler").tag(RecipeCategory?.none)
                    ForEach(RecipeCategory.allCases, id: \.self) { Text($0.displayName).tag(Optional($0)) }
                }
                Picker("Süre", selection: $time) {
                    Text("Her süre").tag(TimeFilter?.none)
                    ForEach(TimeFilter.allCases, id: \.self) { Text($0.displayName).tag(Optional($0)) }
                }
                Section("Tercihler") {
                    ForEach(DietaryTag.allCases, id: \.self) { tag in
                        Toggle(tag.displayName, isOn: binding(for: tag))
                    }
                    Toggle("Sevmediklerimi çıkar", isOn: $excludeDisliked)
                    Toggle("Sadece favorilerim", isOn: $onlyFavorites)
                }
                if hasActiveFilters {
                    Button("Filtreleri temizle", role: .destructive, action: clearFilters)
                }
            } label: {
                Image(systemName: hasActiveFilters
                      ? "line.3.horizontal.decrease.circle.fill"
                      : "line.3.horizontal.decrease.circle")
                    .font(.system(size: 20))
                    .foregroundStyle(hasActiveFilters ? Color.tomato : Color.ink)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Filtreler")
        }
    }

    private func binding(for tag: DietaryTag) -> Binding<Bool> {
        Binding(
            get: { tags.contains(tag) },
            set: { isOn in
                if isOn { tags.insert(tag) } else { tags.remove(tag) }
            }
        )
    }

    private func clearFilters() {
        category = nil
        time = nil
        tags = []
        excludeDisliked = false
        onlyFavorites = false
    }
}

/// "🍳 Kahvaltı · 3" with the emoji on a soft disc of the category colour.
private struct CategorySectionHeader: View {
    let category: RecipeCategory
    let count: Int

    var body: some View {
        HStack(spacing: 10) {
            Text(category.emoji)
                .font(.system(size: 18))
                .frame(width: 34, height: 34)
                .background(Circle().fill(category.tintLight.opacity(0.35)))
            Text(category.displayName)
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
