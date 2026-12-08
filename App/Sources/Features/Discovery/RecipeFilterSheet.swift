import NeYesemCore
import SwiftUI

/// "Filtrele" sheet: edits the browser's filters live and shows how many recipes remain.
struct RecipeFilterSheet: View {
    @Binding var filters: DiscoveryFilters
    /// Results for the current filters, computed by the browser.
    let resultCount: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    group(String(localized: "Kategori"), symbol: "square.grid.2x2.fill", tint: .saffron) {
                        ForEach(RecipeCategory.allCases, id: \.self) { category in
                            DiscoveryFilterChip(
                                title: category.displayName.localizedKey, emoji: category.emoji, tint: category.tint,
                                isSelected: filters.categories.contains(category)
                            ) {
                                filters.categories = DiscoveryFilters.toggling(filters.categories, category)
                            }
                            .accessibilityIdentifier("filter_category_\(category.rawValue)")
                        }
                    }
                    group(String(localized: "Ne zaman, kimin için?"), symbol: "sparkles", tint: .plum) {
                        ForEach(RecipeOccasion.allCases, id: \.self) { occasion in
                            DiscoveryFilterChip(
                                title: occasion.displayName.localizedKey, emoji: occasion.emoji, tint: .plum,
                                isSelected: filters.occasions.contains(occasion)
                            ) {
                                filters.occasions = DiscoveryFilters.toggling(filters.occasions, occasion)
                            }
                            .accessibilityIdentifier("filter_occasion_\(occasion.rawValue)")
                        }
                    }
                    group(String(localized: "Süre"), symbol: "clock.fill", tint: .saffron) {
                        DiscoveryFilterChip(title: String(localized: "Farketmez"), tint: .saffron, isSelected: filters.maxMinutes == nil) {
                            filters.maxMinutes = nil
                        }
                        .accessibilityIdentifier("filter_time_any")
                        ForEach(DiscoveryFilters.timeOptions, id: \.self) { minutes in
                            DiscoveryFilterChip(title: String(localized: "≤ \(minutes) dk"), tint: .saffron,
                                                isSelected: filters.maxMinutes == minutes) {
                                filters.maxMinutes = filters.maxMinutes == minutes ? nil : minutes
                            }
                            .accessibilityIdentifier("filter_time_\(minutes)")
                        }
                    }
                    group(String(localized: "Zorluk"), symbol: "flame.fill", tint: .tomato) {
                        ForEach(Difficulty.allCases, id: \.self) { difficulty in
                            DiscoveryFilterChip(
                                title: difficulty.displayName.localizedKey, tint: difficulty.tint,
                                isSelected: filters.difficulties.contains(difficulty)
                            ) {
                                filters.difficulties = DiscoveryFilters.toggling(filters.difficulties, difficulty)
                            }
                            .accessibilityIdentifier("filter_difficulty_\(difficulty.rawValue)")
                        }
                    }
                    group(String(localized: "Yöre"), symbol: "map.fill", tint: .olive) {
                        ForEach(CuisineRegion.allCases, id: \.self) { region in
                            DiscoveryFilterChip(
                                title: region.displayName.localizedKey, emoji: region.emoji, tint: region.discoveryTint,
                                isSelected: filters.regions.contains(region)
                            ) {
                                filters.regions = DiscoveryFilters.toggling(filters.regions, region)
                            }
                            .accessibilityIdentifier("filter_region_\(region.rawValue)")
                        }
                    }
                    group(String(localized: "Beslenme"), symbol: "leaf.fill", tint: .olive) {
                        ForEach(DietaryTag.allCases, id: \.self) { tag in
                            DiscoveryFilterChip(
                                title: tag.displayName.localizedKey, tint: .olive,
                                isSelected: filters.dietaryTags.contains(tag)
                            ) {
                                filters.dietaryTags = DiscoveryFilters.toggling(filters.dietaryTags, tag)
                            }
                            .accessibilityIdentifier("filter_diet_\(tag.rawValue)")
                        }
                    }
                    toggles
                }
                .padding(20)
            }
            .readableContentWidth()
            .paperBackground()
            .navigationTitle("Filtrele")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Temizle") {
                        filters = .empty
                    }
                    .disabled(filters.isEmpty)
                    .accessibilityIdentifier("filter_clear")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(Color.inkSoft)
                    }
                    .accessibilityLabel("Kapat")
                }
            }
            .safeAreaInset(edge: .bottom) { applyButton.readableContentWidth() }
            .animation(.snappy, value: filters)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var toggles: some View {
        VStack(spacing: 0) {
            Toggle("Sadece yapabileceklerim", isOn: $filters.onlyCookable)
                .accessibilityIdentifier("filter_only_cookable")
            Divider().overlay(Color.rule).padding(.vertical, 8)
            Toggle("Sevmediklerimi çıkar", isOn: $filters.excludeDisliked)
                .accessibilityIdentifier("filter_exclude_disliked")
            Divider().overlay(Color.rule).padding(.vertical, 8)
            Toggle("Sadece favorilerim", isOn: $filters.onlyFavorites)
                .accessibilityIdentifier("filter_only_favorites")
        }
        .font(.body.weight(.medium))
        .foregroundStyle(Color.ink)
        .tint(Color.olive)
        .padding(16)
        .cardSurface()
    }

    private var applyButton: some View {
        Button {
            dismiss()
        } label: {
            Text(resultCount == 0 ? "Sonuç yok" : "\(resultCount) tarifi göster")
                .contentTransition(.numericText(value: Double(resultCount)))
        }
        .buttonStyle(PrimaryButtonStyle(color: .tomato))
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Color.paper.opacity(0.96).ignoresSafeArea())
        .accessibilityIdentifier("filter_apply")
    }

    private func group<Content: View>(
        _ title: String,
        symbol: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: title, symbol: symbol, tint: tint)
            DiscoveryFlowLayout {
                content()
            }
        }
    }
}
