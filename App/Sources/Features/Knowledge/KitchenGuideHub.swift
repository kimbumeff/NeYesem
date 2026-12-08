import NeYesemCore
import SwiftUI

/// "Mutfak Rehberi": entry to technique guides, the unit converter, the ingredient encyclopedia
/// and curated collections, plus a technique of the day. Push inside a NavigationStack (or wrap
/// in one when presenting as a sheet). Needs `KitchenStore` and `AppAnalytics` in the environment.
/// - Parameter remoteJSON: Remote Config `curated_collections_json` value (nil → bundled).
struct KitchenGuideHub: View {
    var remoteJSON: String?

    private static let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                LazyVGrid(columns: Self.columns, spacing: 14) {
                    NavigationLink {
                        TechniqueGuidesView()
                    } label: {
                        HubTile(emoji: "👩‍🍳", title: String(localized: "Teknikler"),
                                subtitle: String(localized: "\(KnowledgeContent.techniques.count) adım adım rehber"), tint: .tomato)
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityIdentifier("hub.techniques")

                    NavigationLink {
                        KitchenConverterView()
                    } label: {
                        HubTile(emoji: "⚖️", title: String(localized: "Ölçü çevirici"),
                                subtitle: String(localized: "Bardak, kaşık, gram, fırın"), tint: .saffron)
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityIdentifier("hub.converter")

                    NavigationLink {
                        IngredientEncyclopediaView()
                    } label: {
                        HubTile(emoji: "🥕", title: String(localized: "Malzemeler"),
                                subtitle: String(localized: "\(KnowledgeContent.illustratedIngredients.count) malzeme rehberi"), tint: .olive)
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityIdentifier("hub.encyclopedia")

                    NavigationLink {
                        CuratedCollectionsListView(remoteJSON: remoteJSON)
                    } label: {
                        HubTile(emoji: "📚", title: String(localized: "Koleksiyonlar"),
                                subtitle: String(localized: "Seçilmiş tarif listeleri"), tint: .plum)
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityIdentifier("hub.collections")
                }
                techniqueOfTheDay
                CuratedCollectionsRail(remoteJSON: remoteJSON, title: String(localized: "Öne çıkan koleksiyonlar"))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Mutfak Rehberi")
        .navigationBarTitleDisplayMode(.large)
        .accessibilityIdentifier("knowledge.hub")
    }

    private var header: some View {
        Text("Pilavın tane tane olmasından fırının derecesine, mutfakta aklına takılan her şey burada.")
            .font(.subheadline)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var techniqueOfTheDay: some View {
        let guides = KnowledgeContent.techniques
        if !guides.isEmpty {
            let day = Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 1
            let guide = guides[day % guides.count]
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: String(localized: "Günün püf noktası"), symbol: "lightbulb.fill", tint: .saffron)
                NavigationLink {
                    TechniqueGuideDetailView(guide: guide)
                } label: {
                    TechniqueGuideRow(guide: guide)
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityIdentifier("hub.tipOfTheDay")
            }
        }
    }
}

/// Big square-ish tile on the hub.
struct HubTile: View {
    let emoji: String
    let title: String
    let subtitle: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(emoji)
                .font(.system(size: 30))
                .frame(width: 54, height: 54)
                .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text(title)
                .font(.system(.headline, design: .serif, weight: .bold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .cardSurface()
        .overlay(alignment: .topTrailing) {
            Image(systemName: "arrow.up.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(tint)
                .padding(14)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(subtitle)
        .accessibilityAddTraits(.isButton)
    }
}
