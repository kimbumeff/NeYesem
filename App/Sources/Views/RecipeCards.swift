import NeYesemCore
import SwiftUI

/// Large card for horizontal rails: full-bleed artwork, category tag, serif title, pills.
struct RecipeCard: View {
    let match: RecipeMatch
    var width: CGFloat = 228
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipeArtwork(recipe: match.recipe, cornerRadius: 0, emojiSize: 64)
                .frame(width: width, height: 150)
                .overlay(alignment: .topLeading) {
                    CategoryTag(category: match.recipe.category)
                        .padding(10)
                }
                .overlay(alignment: .bottomLeading) {
                    if let region = match.recipe.region, region != .genel {
                        RegionBadge(region: region)
                            .padding(10)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if match.missing.isEmpty {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .heavy))
                            .foregroundStyle(Color.white)
                            .frame(width: 26, height: 26)
                            .background(Color.olive, in: Circle())
                            .padding(10)
                            .accessibilityHidden(true)
                    }
                }
            VStack(alignment: .leading, spacing: 8) {
                Text(match.recipe.title)
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2, reservesSpace: true)
                RecipePills(recipe: match.recipe)
            }
            .padding(14)
        }
        .frame(width: width, alignment: .leading)
        .background(Color.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .strokeBorder(Color.rule.opacity(0.7), lineWidth: 0.5)
        )
        .softShadow()
        .accessibilityElement(children: .combine)
    }
}

/// "🫒 Ege" on a frosted capsule, readable on top of artwork.
struct RegionBadge: View {
    let region: CuisineRegion

    var body: some View {
        HStack(spacing: 4) {
            Text(region.emoji).font(.system(size: 11)).accessibilityHidden(true)
            Text(region.displayName.localizedKey)
                .font(.system(.caption2, design: .rounded, weight: .bold))
                .foregroundStyle(Color.white)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.38), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5))
        .accessibilityLabel("\(region.displayName.localizedKey) mutfağı")
    }
}

/// Small solid capsule naming the category, readable on top of artwork.
struct CategoryTag: View {
    let category: RecipeCategory

    var body: some View {
        HStack(spacing: 4) {
            Text(category.emoji).font(.system(size: 11)).accessibilityHidden(true)
            Text(category.displayName.localizedKey)
                .font(.system(.caption2, design: .rounded, weight: .bold))
                .foregroundStyle(Color.white)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(category.tint, in: Capsule())
        .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
    }
}

/// Home hero: the best recipe's artwork full-bleed under a dark scrim, with title and kitchen stats.
struct HomeHeroCard: View {
    let headline: String
    let recipe: Recipe?
    let ready: Int
    let oneAway: Int
    let pantryCount: Int
    /// 290pt at the default text size; grows with Dynamic Type so the text never clips.
    @ScaledMetric(relativeTo: .largeTitle) private var height: CGFloat = 290

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            artwork
                .frame(maxWidth: .infinity)
                .frame(height: height)
            // Light scrim: clear over most of the artwork, darkening only behind the text.
            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0), location: 0),
                    .init(color: Color.black.opacity(0), location: 0.38),
                    .init(color: Color.black.opacity(0.18), location: 0.62),
                    .init(color: Color.black.opacity(0.58), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            content
                .padding(18)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .softShadow(strength: 1.6)
    }

    @ViewBuilder
    private var artwork: some View {
        if let recipe {
            RecipeArtwork(recipe: recipe, cornerRadius: 0, emojiSize: 110)
        } else {
            Rectangle().fill(Theme.sunriseGradient)
                .overlay { Text("🥘").font(.system(size: 110)) }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .accessibilityHidden(true)
                Text(headline)
                Spacer(minLength: 0)
                Image(systemName: "arrow.right.circle.fill")
                    .scaledFont(size: 24, relativeTo: .subheadline)
                    .accessibilityHidden(true)
            }
            .font(.system(.subheadline, design: .rounded, weight: .bold))
            .foregroundStyle(Color.white.opacity(0.95))
            if let recipe {
                Text(recipe.title)
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
            }
            // Stats stack vertically at accessibility text sizes.
            AdaptiveStack(spacing: 8) {
                HeroStat(value: ready, label: String(localized: "hazır tarif"), tint: .olive)
                HeroStat(value: oneAway, label: String(localized: "1 malzeme uzakta"), tint: .saffron)
                HeroStat(value: pantryCount, label: String(localized: "ürün dolabında"), tint: .tomato)
            }
        }
    }
}

private struct HeroStat: View {
    let value: Int
    let label: String
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Text("\(value)")
                .font(.system(.headline, design: .rounded, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Color.white)
                .frame(minWidth: 26, minHeight: 26)
                .background(tint, in: Circle())
            Text(label)
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .padding(.leading, 4)
        .padding(.trailing, 10)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.32), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
    }
}

/// Ingredient waiting in the pantry, with a freshness pill that warms up as days pass.
struct WaitingItemRow: View {
    let item: InventoryItem
    let days: Int

    private var tint: Color {
        switch days {
        case 7...: return .tomato
        case 5..<7: return .amber
        default: return .olive
        }
    }

    private var note: String {
        switch days {
        case 7...: return String(localized: "hemen kullan")
        case 5..<7: return String(localized: "bu hafta")
        default: return String(localized: "taze")
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            IngredientThumbnail(normalizedName: item.normalizedName, category: item.category, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.ink)
                Text(note)
                    .font(.caption)
                    .foregroundStyle(Color.inkSoft)
            }
            Spacer()
            Text("\(days) gün")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(tint.opacity(0.14), in: Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.displayName), \(days) gündür dolabında")
    }
}
