import NeYesemCore
import SwiftUI

/// Collections with the recipes the user can safely see (allergies and dislikes respected).
@MainActor
enum CuratedCollectionResolver {
    /// Safe matches of `collection`, in collection order.
    static func matches(for collection: CuratedCollection, store: KitchenStore) -> [RecipeMatch] {
        let byId = Dictionary(store.safeMatches.map { ($0.recipe.id, $0) }, uniquingKeysWith: { first, _ in first })
        return collection.recipes(from: store.allRecipes).compactMap { byId[$0.id] }
    }

    /// Collections that still have at least one safe recipe, with those recipes.
    static func nonEmpty(remoteJSON: String?, store: KitchenStore) -> [CuratedCollectionEntry] {
        KnowledgeContent.collections(remoteJSON: remoteJSON).compactMap { collection -> CuratedCollectionEntry? in
            let found = matches(for: collection, store: store)
            return found.isEmpty ? nil : CuratedCollectionEntry(collection: collection, matches: found)
        }
    }
}

/// A collection together with its safe recipes.
struct CuratedCollectionEntry: Identifiable {
    let collection: CuratedCollection
    let matches: [RecipeMatch]

    var id: String { collection.id }
}

/// Collections as a cookbook contents index ("Pazar kahvaltısı ······ 12") for Home and the hub.
/// Needs `KitchenStore`; push target is `CuratedCollectionView`, so it must live inside a
/// NavigationStack. Name kept from the v1 rail for its call sites.
/// - Parameter remoteJSON: Remote Config `curated_collections_json` value (nil → bundled).
struct CuratedCollectionsRail: View {
    @Environment(KitchenStore.self) private var store
    var remoteJSON: String?
    var title = String(appLocalized: "Koleksiyonlar")

    var body: some View {
        let items = CuratedCollectionResolver.nonEmpty(remoteJSON: remoteJSON, store: store)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title)
                CuratedCollectionsIndex(items: items)
            }
            .accessibilityIdentifier("home.collectionsRail")
        }
    }
}

/// Contents rows, one per collection.
private struct CuratedCollectionsIndex: View {
    let items: [CuratedCollectionEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                NavigationLink {
                    CuratedCollectionView(collection: item.collection)
                } label: {
                    ContentsListRow(title: item.collection.displayTitle, count: item.matches.count)
                }
                .buttonStyle(PressableRowStyle())
                .accessibilityIdentifier("collection.\(item.collection.id)")
            }
        }
    }
}

/// All recipes of one collection. Order: collection order or "dolabıma göre" (fewest missing first).
struct CuratedCollectionView: View {
    @Environment(KitchenStore.self) private var store
    let collection: CuratedCollection
    @State private var sortsByPantry = false

    var body: some View {
        let base = CuratedCollectionResolver.matches(for: collection, store: store)
        let matches = sortsByPantry ? base.sorted(by: RecipeOrdering.byAvailability) : base
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s6) {
                header(matches)
                if matches.isEmpty {
                    FolioEmptyBlock(
                        title: String(appLocalized: "Bu koleksiyonda sana uygun tarif yok"),
                        message: String(appLocalized: "Alerjilerine ya da tercihlerine uyan bir tarif bulamadık.")
                    )
                } else {
                    ChoiceSegments(
                        [
                            ChoiceSegments<Bool>.Option(value: false, title: String(appLocalized: "Koleksiyon sırası")),
                            ChoiceSegments<Bool>.Option(value: true, title: String(appLocalized: "Dolabıma göre"))
                        ],
                        selection: $sortsByPantry,
                        identifier: "collection.sort"
                    )
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(matches) { match in
                            NavigationLink {
                                RecipeDetailView(recipe: match.recipe, source: "collection")
                            } label: {
                                RuledRecipeRow(match: match, detail: .missingCount)
                            }
                            .buttonStyle(PressableRowStyle())
                        }
                    }
                }
            }
            .screenMargin()
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s8)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(collection.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("collection.detail.\(collection.id)")
    }

    /// v3: a collage of the collection's dishes, then the serif title, subtitle and count.
    private func header(_ matches: [RecipeMatch]) -> some View {
        let count = matches.count
        return VStack(alignment: .leading, spacing: Space.s2) {
            PlateCollage(recipes: matches.map(\.recipe))
                .padding(.bottom, Space.s2)
            Text(verbatim: collection.displayTitle)
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Space.s2)
                .accessibilityAddTraits(.isHeader)
            if !collection.displaySubtitle.isEmpty {
                Text(verbatim: collection.displaySubtitle)
                    .typeStyle(.lede)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("\(count) tarif")
                .typeStyle(.numeralS)
                .foregroundStyle(Color.inkSoft)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Every collection as a contents index (used by the hub).
struct CuratedCollectionsListView: View {
    @Environment(KitchenStore.self) private var store
    var remoteJSON: String?

    var body: some View {
        let items = CuratedCollectionResolver.nonEmpty(remoteJSON: remoteJSON, store: store)
        ScrollView {
            CuratedCollectionsIndex(items: items)
                .screenMargin()
                .padding(.top, Space.s2)
                .padding(.bottom, Space.s8)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Koleksiyonlar")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("knowledge.collections")
    }
}
