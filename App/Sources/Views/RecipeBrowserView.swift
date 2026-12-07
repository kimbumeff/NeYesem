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
}

struct RecipeBrowserView: View {
    @Environment(KitchenStore.self) private var store
    @State private var mode: DiscoveryMode = .canCookNow
    @State private var searchText = ""
    @State private var category: RecipeCategory?
    @State private var time: TimeFilter?
    @State private var tags: Set<DietaryTag> = []
    @State private var excludeDisliked = false

    private var filter: RecipeFilter {
        RecipeFilter(
            category: category,
            time: time,
            tags: tags,
            searchText: searchText,
            excludeAllergens: true,
            excludeDisliked: excludeDisliked
        )
    }

    private var results: [RecipeMatch] {
        filter.apply(store.rankedMatches, preferences: store.preferences).filter(mode.includes)
    }

    private var hasActiveFilters: Bool {
        category != nil || time != nil || !tags.isEmpty || excludeDisliked
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Görünüm", selection: $mode) {
                        ForEach(DiscoveryMode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("discovery_mode")
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if results.isEmpty {
                    emptyState
                        .listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(results) { match in
                            NavigationLink(value: match.recipe) {
                                RecipeRow(match: match)
                            }
                            .listRowBackground(Color.card)
                            .listRowSeparatorTint(Color.rule)
                        }
                    } footer: {
                        if !store.preferences.allergies.isEmpty {
                            Text("Alerjenlerini içeren tarifler gizlendi.")
                        }
                    }
                }
            }
            .paperBackground()
            .navigationTitle("Tarifler")
            .searchable(text: $searchText, prompt: "Tarif veya malzeme ara")
            .toolbar { filterMenu }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
        }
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
                action: { mode = .oneMissing }
            )
        case .oneMissing, .all:
            EmptyStateView(
                symbol: "magnifyingglass",
                title: "Sonuç yok",
                message: hasActiveFilters || !searchText.isEmpty
                    ? "Filtreleri gevşetmeyi ya da başka bir kelime aramayı dene."
                    : "Bu görünümde gösterecek tarif yok.",
                actionTitle: hasActiveFilters ? "Filtreleri temizle" : nil,
                action: hasActiveFilters ? clearFilters : nil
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
    }
}
