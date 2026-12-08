import NeYesemCore
import SwiftUI

/// "Filtreler" sheet (docs/design/screens/recipes.md "Filtre sheet'i"): kicker groups of boxless
/// words separated by hairlines, system toggles, one coral "{n} tarifi göster" bar. Edits the
/// browser's filters live and shows how many recipes remain.
struct RecipeFilterSheet: View {
    @Binding var filters: DiscoveryFilters
    /// Results for the current filters, computed by the browser.
    let resultCount: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s5) {
                    group(String(localized: "Kategori"), words: categoryWords)
                    Rule(.hair)
                    group(String(localized: "Ne zaman, kimin için?"), words: occasionWords)
                    Rule(.hair)
                    group(String(localized: "Süre"), words: timeWords)
                    group(String(localized: "Zorluk"), words: difficultyWords)
                    group(String(localized: "Yöre"), words: regionWords)
                    group(String(localized: "Beslenme"), words: dietWords)
                    Rule(.hair)
                    toggles
                }
                .screenMargin()
                .padding(.vertical, Space.s4)
            }
            .readableContentWidth()
            .scrollContentBackground(.hidden)
            .background(Color.raised.ignoresSafeArea())
            .navigationTitle("Filtreler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Temizle") {
                        filters = .empty
                    }
                    .buttonStyle(TextButtonStyle())
                    .disabled(filters.isEmpty)
                    .accessibilityIdentifier("filter_clear")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel("Kapat")
                }
            }
            .safeAreaInset(edge: .bottom) { applyBar.readableContentWidth() }
            .animation(Motion.state.animation(reduceMotion: reduceMotion), value: filters)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.raised)
    }

    // MARK: Words

    private var categoryWords: [FilterWord] {
        RecipeCategory.allCases.map { category in
            FilterWord(
                id: "filter_category_\(category.rawValue)",
                title: category.displayName.localizedKey,
                isSelected: filters.categories.contains(category)
            ) {
                filters.categories = DiscoveryFilters.toggling(filters.categories, category)
            }
        }
    }

    private var occasionWords: [FilterWord] {
        RecipeOccasion.allCases.map { occasion in
            FilterWord(
                id: "filter_occasion_\(occasion.rawValue)",
                title: occasion.displayName.localizedKey,
                isSelected: filters.occasions.contains(occasion)
            ) {
                filters.occasions = DiscoveryFilters.toggling(filters.occasions, occasion)
            }
        }
    }

    private var timeWords: [FilterWord] {
        let any = FilterWord(
            id: "filter_time_any",
            title: String(localized: "Farketmez"),
            isSelected: filters.maxMinutes == nil
        ) {
            filters.maxMinutes = nil
        }
        let limits = DiscoveryFilters.timeOptions.map { (minutes: Int) -> FilterWord in
            FilterWord(
                id: "filter_time_\(minutes)",
                title: String(localized: "≤ \(minutes) dk"),
                isSelected: filters.maxMinutes == minutes
            ) {
                filters.maxMinutes = filters.maxMinutes == minutes ? nil : minutes
            }
        }
        return [any] + limits
    }

    private var difficultyWords: [FilterWord] {
        Difficulty.allCases.map { difficulty in
            FilterWord(
                id: "filter_difficulty_\(difficulty.rawValue)",
                title: difficulty.displayName.localizedKey,
                isSelected: filters.difficulties.contains(difficulty)
            ) {
                filters.difficulties = DiscoveryFilters.toggling(filters.difficulties, difficulty)
            }
        }
    }

    private var regionWords: [FilterWord] {
        CuisineRegion.allCases.map { region in
            FilterWord(
                id: "filter_region_\(region.rawValue)",
                title: region.displayName.localizedKey,
                isSelected: filters.regions.contains(region)
            ) {
                filters.regions = DiscoveryFilters.toggling(filters.regions, region)
            }
        }
    }

    private var dietWords: [FilterWord] {
        DietaryTag.allCases.map { tag in
            FilterWord(
                id: "filter_diet_\(tag.rawValue)",
                title: tag.displayName.localizedKey,
                isSelected: filters.dietaryTags.contains(tag)
            ) {
                filters.dietaryTags = DiscoveryFilters.toggling(filters.dietaryTags, tag)
            }
        }
    }

    // MARK: Pieces

    private func group(_ title: String, words: [FilterWord]) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            SectionHeader(title, variant: .inline)
            FilterWordBar(words: words, wraps: true)
        }
    }

    private var toggles: some View {
        VStack(spacing: 0) {
            toggleRow(String(localized: "Sadece yapabileceklerim"), isOn: $filters.onlyCookable, identifier: "filter_only_cookable")
            Rule(.hair)
            toggleRow(String(localized: "Sevmediklerimi çıkar"), isOn: $filters.excludeDisliked, identifier: "filter_exclude_disliked")
            Rule(.hair)
            toggleRow(String(localized: "Sadece favorilerim"), isOn: $filters.onlyFavorites, identifier: "filter_only_favorites")
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>, identifier: String) -> some View {
        Toggle(isOn: isOn) {
            Text(verbatim: title)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
        }
        .tint(Color.cobalt)
        .frame(minHeight: Theme.minRowHeight)
        .accessibilityIdentifier(identifier)
    }

    private var applyBar: some View {
        VStack(spacing: 0) {
            Rule(.hair)
            Button {
                dismiss()
            } label: {
                Text(resultCount == 0 ? "Sonuç yok" : "\(resultCount) tarifi göster")
                    .contentTransition(.numericText(value: Double(resultCount)))
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(resultCount == 0)
            .accessibilityIdentifier("filter_apply")
            .screenMargin()
            .padding(.vertical, Space.s4)
        }
        .background(Color.raised.ignoresSafeArea())
    }
}
