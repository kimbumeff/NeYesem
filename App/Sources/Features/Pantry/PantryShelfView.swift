import NeYesemCore
import SwiftUI

/// "Raf" layout of Dolabım (roadmap #16, v3): the pantry as shelves — Buzdolabı, Dondurucu,
/// Dolap — each a wrap of ingredient tiles (freshness ring, name, freshness word) standing on a
/// soft shelf board. Soonest to spoil first on every shelf. Tap a tile to edit it. The list
/// layout stays the default (search, swipe, inline −/+); this one is for looking.
struct PantryShelfView: View {
    let items: [InventoryItem]
    let daysLeft: (InventoryItem) -> Int?
    let onEdit: (InventoryItem) -> Void

    @Environment(\.dynamicTypeSize) private var tileTypeSize
    @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 92

    /// Explicit: the private `@ScaledMetric` would make the memberwise init private.
    init(items: [InventoryItem], daysLeft: @escaping (InventoryItem) -> Int?, onEdit: @escaping (InventoryItem) -> Void) {
        self.items = items
        self.daysLeft = daysLeft
        self.onEdit = onEdit
    }

    private struct Shelf: Identifiable {
        let id: String
        let title: String
        let symbol: String
        let items: [InventoryItem]
    }

    /// Shelves in kitchen order; items with no known place go on a last "Diğer" shelf.
    private var shelves: [Shelf] {
        let placed = Dictionary(grouping: items) { item in
            item.storage ?? ShelfLife.defaultStorage(for: item.normalizedName, category: item.category)
        }
        let order: [StorageLocation] = [.buzdolabi, .dondurucu, .dolap]
        var result: [Shelf] = order.compactMap { place in
            guard let shelfItems = placed[place], !shelfItems.isEmpty else { return nil }
            return Shelf(
                id: place.rawValue,
                title: place.displayName.localizedKey,
                symbol: place.storageSymbol,
                items: sorted(shelfItems)
            )
        }
        if let unplaced = placed[nil], !unplaced.isEmpty {
            result.append(Shelf(id: "other", title: String(appLocalized: "Diğer"), symbol: "square.grid.2x2", items: sorted(unplaced)))
        }
        return result
    }

    /// Soonest to spoil first; undated after, alphabetically.
    private func sorted(_ shelfItems: [InventoryItem]) -> [InventoryItem] {
        shelfItems.sorted { lhs, rhs in
            switch (daysLeft(lhs), daysLeft(rhs)) {
            case let (l?, r?) where l != r: return l < r
            case (_?, nil): return true
            case (nil, _?): return false
            default: return TurkishCollation.areInIncreasingOrder(lhs.displayName, rhs.displayName)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s6) {
            ForEach(shelves) { shelf in
                shelfView(shelf)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("inventory_shelves")
    }

    private func shelfView(_ shelf: Shelf) -> some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            AdaptiveStack(spacing: Space.s2) {
                if !tileTypeSize.isAccessibilitySize {
                    Image(systemName: shelf.symbol)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.inkSoft)
                        .accessibilityHidden(true)
                }
                Kicker(shelf.title)
                if !tileTypeSize.isAccessibilitySize { Spacer(minLength: Space.s2) }
                Text(verbatim: "\(shelf.items.count)")
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.inkSoft)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            LazyVGrid(
                columns: [
                    GridItem(
                        tileTypeSize.isAccessibilitySize ? .flexible() : .adaptive(minimum: tileWidth),
                        spacing: Space.s2,
                        alignment: .top
                    )
                ],
                alignment: .leading,
                spacing: Space.s4
            ) {
                ForEach(shelf.items) { item in
                    tile(item)
                }
            }
            .padding(.horizontal, Space.s3)
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s5)
            .background(alignment: .bottom) { board }
            .background(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(Color.raised.opacity(0.6))
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("inventory_shelf_\(shelf.id)")
    }

    /// The shelf board: a warm strip with a soft shadow under the tiles.
    private var board: some View {
        RoundedRectangle(cornerRadius: Space.s1, style: .continuous)
            .fill(Color.rule)
            .frame(height: Space.s2)
            .shadow(color: Color.shadowWarm.opacity(0.18), radius: 4, y: 3)
            .padding(.horizontal, Space.s1)
            .accessibilityHidden(true)
    }

    private func tile(_ item: InventoryItem) -> some View {
        let left = daysLeft(item)
        return Button {
            onEdit(item)
        } label: {
            VStack(spacing: Space.s1) {
                FreshnessRing(ingredient: item.normalizedName, daysLeft: left, diameter: min(tileWidth, 132) * 0.7)
                Text(IngredientNames.displayStored(item.displayName))
                    .typeStyle(.footnote)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                freshnessWord(item, daysLeft: left)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spokenLabel(item, daysLeft: left)))
        .accessibilityHint(Text("Düzenlemek için dokun"))
        .accessibilityIdentifier("shelf_item_\(item.normalizedName)")
    }

    @ViewBuilder
    private func freshnessWord(_ item: InventoryItem, daysLeft: Int?) -> some View {
        if let daysLeft, let word = FreshnessRing.word(daysLeft: daysLeft) {
            Text(verbatim: word)
                .typeStyle(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(FreshnessRing.tint(daysLeft: daysLeft))
        } else if item.noExpiry {
            Text("tarih yok")
                .typeStyle(.caption)
                .foregroundStyle(Color.inkSoft)
        } else {
            Text(verbatim: " ")
                .typeStyle(.caption)
        }
    }

    /// "Yoğurt, 1 kase, Yarın" like the list rows.
    private func spokenLabel(_ item: InventoryItem, daysLeft: Int?) -> String {
        var parts = [IngredientNames.displayStored(item.displayName)]
        if let quantity = item.quantityText { parts.append(quantity) }
        if let daysLeft {
            parts.append(ShelfLife.localizedBadgeText(daysLeft: daysLeft))
        } else if item.noExpiry {
            parts.append(String(appLocalized: "Tarih yok"))
        }
        return parts.joined(separator: ", ")
    }
}
