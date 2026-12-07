import SwiftUI
import WidgetKit

/// "Bugün ne pişirsem?": one recipe idea from what is in the pantry, rotating every few hours.
struct SuggestionWidget: Widget {
    static let kind = "NeYesemSuggestionWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: SuggestionProvider()) { entry in
            SuggestionWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color.wPaper }
        }
        .configurationDisplayName("Bugün ne pişirsem?")
        .description("Dolabındakilerle pişirebileceğin bir tarif önerisi.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct SuggestionProvider: TimelineProvider {
    /// A new idea every few hours, for half a day; the app refreshes the data when it changes.
    private static let rotationHours = 3
    private static let rotationSteps = 4

    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: WidgetSnapshotSource.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        let stored = WidgetSnapshotSource.current()
        let snapshot = context.isPreview && stored.suggestions.isEmpty ? WidgetSnapshotSource.sample : stored
        completion(SnapshotEntry(date: Date(), snapshot: snapshot, suggestionIndex: Self.index(at: Date(), count: snapshot.suggestions.count)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let snapshot = WidgetSnapshotSource.current()
        let now = Date()
        let entries = (0..<Self.rotationSteps).map { step -> SnapshotEntry in
            let date = now.addingTimeInterval(Double(step * Self.rotationHours) * 3600)
            return SnapshotEntry(
                date: date,
                snapshot: snapshot,
                suggestionIndex: Self.index(at: date, count: snapshot.suggestions.count)
            )
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    /// Rotates through the ideas by the time of day (the view puts breakfast first in the morning).
    static func index(at date: Date, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let hour = Calendar.current.component(.hour, from: date)
        return (hour / rotationHours) % count
    }
}

struct SuggestionWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    private var recipe: WidgetRecipe? {
        let ideas = Self.ordered(entry.snapshot.suggestions, at: entry.date)
        guard !ideas.isEmpty else { return nil }
        return ideas[entry.suggestionIndex % ideas.count]
    }

    var body: some View {
        Group {
            if let recipe {
                if family == .systemMedium {
                    medium(recipe)
                } else {
                    small(recipe)
                }
            } else {
                WidgetEmptyMessage(
                    symbol: "frying.pan",
                    title: "Bugün ne pişirsem?",
                    message: "Dolabına birkaç ürün ekle, sana tarif önerelim."
                )
            }
        }
        .widgetURL(recipe.map { NeYesemDeepLink.recipe(id: $0.id).url } ?? NeYesemDeepLink.pantry.url)
    }

    private func small(_ recipe: WidgetRecipe) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetRecipeArt(recipe: recipe, cornerRadius: 12)
                .frame(maxWidth: .infinity)
                .frame(height: 62)
            Text(recipe.title)
                .font(.system(.subheadline, design: .serif, weight: .bold))
                .foregroundStyle(Color.wInk)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                timeLabel(recipe)
                Spacer(minLength: 0)
                statusDot(recipe)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(recipe))
    }

    private func medium(_ recipe: WidgetRecipe) -> some View {
        HStack(spacing: 14) {
            WidgetRecipeArt(recipe: recipe, cornerRadius: 16)
                .frame(width: 118)
                .frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 6) {
                WidgetEyebrow(text: "Bugün ne pişirsem?", symbol: "sparkles")
                Text(recipe.title)
                    .font(.system(.title3, design: .serif, weight: .bold))
                    .foregroundStyle(Color.wInk)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(recipe.categoryName)
                    .font(.caption)
                    .foregroundStyle(Color.wInkSoft)
                    .lineLimit(1)
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    timeLabel(recipe)
                    statusChip(recipe)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(recipe))
    }

    private func timeLabel(_ recipe: WidgetRecipe) -> some View {
        Label("\(recipe.minutes) dk", systemImage: "clock")
            .font(.system(.caption2, design: .rounded, weight: .semibold))
            .foregroundStyle(Color.wInkSoft)
            .labelStyle(.titleAndIcon)
            .lineLimit(1)
    }

    private func statusDot(_ recipe: WidgetRecipe) -> some View {
        Image(systemName: recipe.missingCount == 0 ? "checkmark.circle.fill" : "cart.circle.fill")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(recipe.missingCount == 0 ? Color.wOlive : Color.wAmber)
    }

    private func statusChip(_ recipe: WidgetRecipe) -> some View {
        let ready = recipe.missingCount == 0
        return Text(Self.statusText(recipe))
            .font(.system(.caption2, design: .rounded, weight: .bold))
            .foregroundStyle(ready ? Color.wOlive : Color.wAmber)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.wWell))
    }

    private func accessibilityText(_ recipe: WidgetRecipe) -> String {
        "Bugün ne pişirsem: \(recipe.title), \(recipe.minutes) dakika, \(Self.statusText(recipe))"
    }

    static func statusText(_ recipe: WidgetRecipe) -> String {
        switch recipe.missingCount {
        case 0: return "Dolabındakilerle"
        case 1: return "1 malzeme eksik"
        default: return "\(recipe.missingCount) malzeme eksik"
        }
    }

    /// Mornings lead with breakfast recipes when there are any.
    static func ordered(_ ideas: [WidgetRecipe], at date: Date) -> [WidgetRecipe] {
        let hour = Calendar.current.component(.hour, from: date)
        guard (5..<11).contains(hour) else { return ideas }
        let breakfast = ideas.filter { $0.categoryKey == "kahvalti" }
        return breakfast.isEmpty ? ideas : breakfast + ideas.filter { $0.categoryKey != "kahvalti" }
    }
}
