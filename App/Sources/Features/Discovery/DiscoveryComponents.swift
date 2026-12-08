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

// MARK: - Chips

/// Selectable capsule used in the filter sheet.
struct DiscoveryFilterChip: View {
    let title: String
    var emoji: String?
    var tint: Color = .tomato
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let emoji {
                    Text(emoji).font(.system(size: 17))
                }
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                if isSelected {
                    Image(systemName: "checkmark")
                        .scaledFont(size: 11, weight: .heavy, relativeTo: .subheadline)
                }
            }
            .foregroundStyle(isSelected ? Color.white : Color.ink)
            .padding(.horizontal, 13)
            .frame(minHeight: 38)
            .background(Capsule().fill(isSelected ? tint : tint.opacity(0.12)))
            .overlay(Capsule().strokeBorder(tint.opacity(isSelected ? 0 : 0.28), lineWidth: 1))
            .contentShape(Capsule())
            .expandedHitArea(3, edges: .vertical)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

/// Small static capsule for occasions and regions on the detail page.
struct RecipeInfoChip: View {
    let emoji: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(spacing: 5) {
            Text(emoji).font(.system(size: 13)).accessibilityHidden(true)
            Text(text)
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(tint.opacity(0.13), in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.25), lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }
}

/// Region, occasions and diet tags of a recipe as wrapping chips.
struct RecipeTagCloud: View {
    let recipe: Recipe

    var isEmpty: Bool {
        recipe.region == nil && recipe.occasions.isEmpty && recipe.dietaryTags.isEmpty
    }

    var body: some View {
        DiscoveryFlowLayout(spacing: 6, lineSpacing: 6) {
            if let region = recipe.region {
                RecipeInfoChip(emoji: region.emoji, text: region.displayName.localizedKey, tint: region.discoveryTint)
            }
            ForEach(recipe.occasions, id: \.self) { occasion in
                RecipeInfoChip(emoji: occasion.emoji, text: occasion.displayName.localizedKey, tint: .saffron)
            }
            ForEach(recipe.dietaryTags, id: \.self) { tag in
                TagChip(text: tag.displayName.localizedKey)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recipe_tags")
    }
}

// MARK: - Regions

/// "Yöresel" carousel tile: region emoji on its colour, name and recipe count.
struct RegionTile: View {
    let region: CuisineRegion
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(region.emoji)
                .font(.system(size: 30))
                .frame(width: 50, height: 50)
                .background(Color.white.opacity(0.28), in: Circle())
            Spacer(minLength: 0)
            Text(region.displayName.localizedKey)
                .font(.system(.subheadline, design: .serif, weight: .bold))
                .foregroundStyle(Color.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text("\(count) tarif")
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.9))
        }
        .padding(12)
        .frame(width: 128, height: 140, alignment: .leading)
        .background(
            LinearGradient(colors: [region.discoveryTint.opacity(0.75), region.discoveryTint],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .softShadow()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(region.displayName.localizedKey) mutfağı, \(count) tarif")
    }
}

// MARK: - Home

/// Home category tile: a large emoji on the category gradient with the name below.
struct HomeCategoryTile: View {
    let category: RecipeCategory

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(category.gradient)
                Circle()
                    .fill(Color.white.opacity(0.22))
                    .frame(width: 30, height: 30)
                    .offset(x: -14, y: -14)
                Text(category.emoji)
                    .font(.system(size: 34))
                    .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
            }
            .frame(width: 66, height: 66)
            .softShadow()
            Text(category.displayName.localizedKey)
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(width: 78)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(category.displayName.localizedKey)
        .accessibilityAddTraits(.isButton)
    }
}

/// "Favorilerim" entry card on Home.
struct FavoritesEntryCard: View {
    let count: Int

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "heart.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 48, height: 48)
                .background(
                    LinearGradient(colors: [Color.plum, Color.tomato], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: Circle()
                )
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Favorilerim")
                    .font(.display(19))
                    .foregroundStyle(Color.ink)
                Text(count == 0 ? "Beğendiğin tarifleri kalple kaydet" : "\(count) kayıtlı tarif ve koleksiyonların")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.inkSoft.opacity(0.6))
                .accessibilityHidden(true)
        }
        .padding(14)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}
