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

    private static let palette: [Color] = [.tomato, .olive, .plum, .amber, .saffron]

    /// Stable accent per collection id.
    static func tint(for collection: CuratedCollection) -> Color {
        let sum = collection.id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[sum % palette.count]
    }
}

/// A collection together with its safe recipes.
struct CuratedCollectionEntry: Identifiable {
    let collection: CuratedCollection
    let matches: [RecipeMatch]

    var id: String { collection.id }
}

/// Horizontal rail of collection cards for Home. Needs `KitchenStore`; push target is
/// `CuratedCollectionView`, so it must live inside a NavigationStack.
/// - Parameter remoteJSON: Remote Config `curated_collections_json` value (nil → bundled).
struct CuratedCollectionsRail: View {
    @Environment(KitchenStore.self) private var store
    var remoteJSON: String?
    var title = String(localized: "Koleksiyonlar")

    var body: some View {
        let items = CuratedCollectionResolver.nonEmpty(remoteJSON: remoteJSON, store: store)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: title, symbol: "square.stack.3d.up.fill", tint: .plum)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 14) {
                        ForEach(items) { item in
                            NavigationLink {
                                CuratedCollectionView(collection: item.collection)
                            } label: {
                                CuratedCollectionCard(collection: item.collection, matches: item.matches)
                            }
                            .buttonStyle(PressableCardStyle())
                            .railScrollTransition()
                            .accessibilityIdentifier("collection.\(item.collection.id)")
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
                .scrollTargetBehavior(.viewAligned)
                .padding(.horizontal, -20)
                .padding(.vertical, -12)
            }
            .accessibilityIdentifier("home.collectionsRail")
        }
    }
}

/// Card: artwork of the first recipe under a warm scrim, emoji badge, title and count.
struct CuratedCollectionCard: View {
    let collection: CuratedCollection
    let matches: [RecipeMatch]
    var width: CGFloat = 200
    var height: CGFloat = 220

    var body: some View {
        let tint = CuratedCollectionResolver.tint(for: collection)
        ZStack(alignment: .bottomLeading) {
            Group {
                if let first = matches.first {
                    RecipeArtwork(recipe: first.recipe, cornerRadius: 0, emojiSize: 56)
                } else {
                    tint
                }
            }
            .frame(width: width, height: height)
            .clipped()
            LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.25), Color.black.opacity(0.72)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Text(collection.emoji)
                    .font(.system(size: 26))
                    .frame(width: 46, height: 46)
                    .background(tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.bottom, 4)
                    .accessibilityHidden(true)
                Text(collection.title)
                    .font(.system(.title3, design: .serif, weight: .bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if !collection.subtitle.isEmpty {
                    Text(collection.subtitle)
                        .font(.footnote)
                        .foregroundStyle(Color.white.opacity(0.88))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Text("\(matches.count) tarif")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.22), in: Capsule())
                    .padding(.top, 2)
            }
            .padding(14)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .softShadow()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(collection.title)
        .accessibilityValue("\(collection.subtitle), \(matches.count) tarif")
        .accessibilityAddTraits(.isButton)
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
            VStack(alignment: .leading, spacing: 18) {
                banner(count: matches.count)
                if matches.isEmpty {
                    EmptyStateView(
                        symbol: "square.stack.3d.up.slash",
                        title: String(localized: "Bu koleksiyonda sana uygun tarif yok"),
                        message: String(localized: "Alerjilerine ya da tercihlerine uyan bir tarif bulamadık."),
                        tint: .plum
                    )
                } else {
                    Picker("Sıralama", selection: $sortsByPantry) {
                        Text("Koleksiyon sırası").tag(false)
                        Text("Dolabıma göre").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("collection.sort")
                    LazyVStack(spacing: 12) {
                        ForEach(Array(matches.enumerated()), id: \.element.id) { index, match in
                            NavigationLink {
                                RecipeDetailView(recipe: match.recipe, source: "collection")
                            } label: {
                                RecipeRow(match: match)
                                    .padding(.horizontal, 12)
                                    .cardSurface()
                            }
                            .buttonStyle(PressableCardStyle())
                            .staggeredAppear(index)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(collection.title)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("collection.detail.\(collection.id)")
    }

    private func banner(count: Int) -> some View {
        let tint = CuratedCollectionResolver.tint(for: collection)
        return HStack(spacing: 16) {
            Text(collection.emoji)
                .font(.system(size: 42))
                .frame(width: 76, height: 76)
                .background(Color.white.opacity(0.25), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(collection.title)
                    .font(.display(26))
                    .foregroundStyle(Color.white)
                if !collection.subtitle.isEmpty {
                    Text(collection.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.9))
                }
                Text("\(count) tarif")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.white)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(
            LinearGradient(colors: [tint.opacity(0.8), tint], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
        )
        .softShadow()
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }
}

/// Grid of every collection (used by the hub).
struct CuratedCollectionsListView: View {
    @Environment(KitchenStore.self) private var store
    var remoteJSON: String?

    private static let columns = [GridItem(.adaptive(minimum: 160), spacing: 14)]

    var body: some View {
        let items = CuratedCollectionResolver.nonEmpty(remoteJSON: remoteJSON, store: store)
        ScrollView {
            LazyVGrid(columns: Self.columns, spacing: 14) {
                ForEach(items) { item in
                    NavigationLink {
                        CuratedCollectionView(collection: item.collection)
                    } label: {
                        CuratedCollectionCard(collection: item.collection, matches: item.matches, width: 160, height: 200)
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityIdentifier("collection.\(item.collection.id)")
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Koleksiyonlar")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("knowledge.collections")
    }
}
