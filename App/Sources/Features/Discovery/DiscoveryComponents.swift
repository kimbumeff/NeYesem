import NeYesemCore
import SwiftUI

// MARK: - Flow layout

/// Lays chips out left to right and wraps to a new line when the row is full.
struct DiscoveryFlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, maxWidth: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let arrangement = arrange(subviews, maxWidth: bounds.width)
        for index in subviews.indices {
            let origin = arrangement.origins[index]
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                anchor: .topLeading,
                proposal: ProposedViewSize(arrangement.sizes[index])
            )
        }
    }

    private func arrange(_ subviews: Subviews, maxWidth: CGFloat) -> (origins: [CGPoint], sizes: [CGSize], size: CGSize) {
        var origins: [CGPoint] = []
        var sizes: [CGSize] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            var size = subview.sizeThatFits(.unspecified)
            if size.width > maxWidth {
                size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            }
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            sizes.append(size)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (origins, sizes, CGSize(width: widest, height: y + rowHeight))
    }
}

// MARK: - Words (v1 chips, v2 bodies)

/// v1 filter chip, now a boxless underlined word (SYSTEM.md §5.9). `emoji` and `tint` are kept
/// for source compatibility and ignored.
struct DiscoveryFilterChip: View {
    let title: String
    var emoji: String?
    var tint: Color = .accent
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        FilterWordButton(title: title, isSelected: isSelected, action: action)
    }
}

/// Static info word for occasions and regions: plain `meta` text, no capsule or emoji.
struct RecipeInfoChip: View {
    let emoji: String
    let text: String
    let tint: Color

    var body: some View {
        Text(verbatim: text)
            .typeStyle(.meta)
            .foregroundStyle(Color.inkSoft)
            .lineLimit(1)
    }
}

/// Region, occasions and diet tags of a recipe as one plain text line
/// ("Ege · Hızlı · Vejetaryen"), no emoji (recipe-detail.md ⑬).
struct RecipeTagCloud: View {
    let recipe: Recipe

    var isEmpty: Bool {
        recipe.region == nil && recipe.occasions.isEmpty && recipe.dietaryTags.isEmpty
    }

    private var words: [String] {
        var parts: [String] = []
        if let region = recipe.region { parts.append(region.displayName.localizedKey) }
        parts.append(contentsOf: recipe.occasions.map { $0.displayName.localizedKey })
        parts.append(contentsOf: recipe.dietaryTags.map { $0.displayName.localizedKey })
        return parts
    }

    var body: some View {
        Text(verbatim: words.joined(separator: " · "))
            .typeStyle(.meta)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("recipe_tags")
    }
}

// MARK: - Regions

/// Region entry as a contents-list row: "Ege ········ 12" (SYSTEM.md §5.8).
struct RegionTile: View {
    let region: CuisineRegion
    let count: Int

    var body: some View {
        ContentsListRow(title: region.displayName.localizedKey, count: count)
    }
}

// MARK: - Home

/// Category word with its 2pt print-tone rule under it (SYSTEM.md §1.2). No emoji, no disc.
struct HomeCategoryTile: View {
    let category: RecipeCategory

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text(verbatim: category.displayName.localizedKey)
                .typeStyle(.rowTitle)
                .foregroundStyle(Color.ink)
                .lineLimit(1)
            Rule(.category(category.tint))
        }
        .frame(minHeight: Theme.minHit)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(category.displayName.localizedKey)
        .accessibilityAddTraits(.isButton)
    }
}

/// "Favorilerim" entry row: title, count line, chevron; hairline separation comes from the list.
struct FavoritesEntryCard: View {
    let count: Int

    var body: some View {
        HStack(spacing: Space.s3) {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text("Favorilerim")
                    .typeStyle(.rowTitle)
                    .foregroundStyle(Color.ink)
                Text(count == 0 ? "Beğendiğin tarifleri kalple kaydet" : "\(count) kayıtlı tarif ve koleksiyonların")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Theme.rowPadding)
        .frame(minHeight: Theme.minRowHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
