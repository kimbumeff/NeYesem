import NeYesemCore
import SwiftUI

/// Small reusable pieces shared across screens.

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?
    var tint: Color = .tomato

    @State private var bounce = 0

    var body: some View {
        VStack(spacing: 10) {
            halo
                .padding(.bottom, 8)
            Text(title)
                .font(.display(22))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(maxWidth: 260)
                    .padding(.top, 10)
            }
        }
        .padding(.vertical, 36)
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity)
        .onAppear { bounce += 1 }
    }

    /// Symbol on a soft two-tone disc with a couple of floating food dots around it.
    private var halo: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [tint.opacity(0.22), Color.saffron.opacity(0.16)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 108, height: 108)
            Circle()
                .fill(Color.card)
                .frame(width: 76, height: 76)
                .softShadow()
            Image(systemName: symbol)
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(tint)
                .symbolEffect(.bounce, value: bounce)
            Circle().fill(Color.saffron).frame(width: 12, height: 12).offset(x: 48, y: -36)
            Circle().fill(Color.olive.opacity(0.8)).frame(width: 9, height: 9).offset(x: -50, y: 30)
            Circle().fill(Color.plum.opacity(0.6)).frame(width: 7, height: 7).offset(x: -40, y: -44)
        }
        .accessibilityHidden(true)
    }
}

/// Section title above content blocks, with an optional trailing note and leading symbol.
struct SectionHeading: View {
    let title: String
    var trailing: String?
    var symbol: String?
    var tint: Color = .tomato

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let symbol {
                Image(systemName: symbol)
                    .scaledFont(size: 15, weight: .bold, relativeTo: .title2)
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.display(21))
                .foregroundStyle(Color.ink)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(trailing ?? "")
        .accessibilityAddTraits(.isHeader)
    }
}

/// "Hepsi dolabında" in a green pill, or what is missing in a tomato pill.
struct AvailabilityBadge: View {
    let match: RecipeMatch
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Label {
            Text(text).lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
        } icon: {
            Image(systemName: match.missing.isEmpty ? "checkmark.circle.fill" : "cart.badge.plus")
        }
        .font(.system(.caption, design: .rounded, weight: .semibold))
        .foregroundStyle(color)
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.12), in: Capsule())
    }

    private var color: Color { match.missing.isEmpty ? .olive : .tomato }

    private var text: String {
        guard match.missing.count == 1, let missing = match.missing.first else { return match.localizedSummary }
        return "\(match.localizedSummary): \(missing.displayName)"
    }
}

/// List row: large artwork, serif title, time/difficulty pills and availability.
struct RecipeRow: View {
    let match: RecipeMatch
    var thumbnailSize: CGFloat = 76
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Artwork above the text at accessibility sizes, so the title is not squeezed.
        AdaptiveStack(spacing: 14) {
            RecipeThumbnail(recipe: match.recipe, size: thumbnailSize)
            VStack(alignment: .leading, spacing: 6) {
                Text(match.recipe.title)
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                RecipePills(recipe: match.recipe)
                AvailabilityBadge(match: match)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// "15 dk · Kolay · Kahvaltı"
struct RecipeMeta: View {
    let recipe: Recipe

    var body: some View {
        Text("\(recipe.cookingTimeMinutes) dk · \(recipe.difficulty.displayName.localizedKey) · \(recipe.category.displayName.localizedKey)")
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(Color.inkSoft)
            .lineLimit(1)
    }
}

extension RecipeMatch {
    /// `summaryText` in the user's language (NeYesemCore keeps it Turkish).
    var localizedSummary: String {
        if missing.isEmpty { return String(localized: "Tüm malzemeler dolabında") }
        if owned.isEmpty { return String(localized: "\(missing.count) malzeme eksik") }
        return String(localized: "\(owned.count) malzemen var · \(missing.count) malzeme eksik")
    }
}

/// Time and difficulty as two small coloured pills, plus calories when known and there is room.
struct RecipePills: View {
    let recipe: Recipe
    var showsCalories = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // Accessibility text sizes: stack the pills instead of clipping them.
            VStack(alignment: .leading, spacing: 6) {
                basePills
                if showsCalories, let kcal = recipe.nutrition?.kcal {
                    MetaPill(symbol: "bolt.heart.fill", text: String(localized: "\(Int(kcal)) kcal"), tint: .tomato)
                }
            }
        } else if showsCalories, let kcal = recipe.nutrition?.kcal {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    basePills
                    MetaPill(symbol: "bolt.heart.fill", text: String(localized: "\(Int(kcal)) kcal"), tint: .tomato)
                }
                HStack(spacing: 6) { basePills }
            }
        } else {
            HStack(spacing: 6) { basePills }
        }
    }

    @ViewBuilder
    private var basePills: some View {
        MetaPill(symbol: "clock.fill", text: String(localized: "\(recipe.cookingTimeMinutes) dk"), tint: .saffron)
        MetaPill(symbol: recipe.difficulty.symbolName, text: recipe.difficulty.displayName.localizedKey,
                 tint: recipe.difficulty.tint)
    }
}

/// Tiny icon + text capsule ("⏱ 15 dk").
struct MetaPill: View {
    let symbol: String
    let text: String
    var tint: Color = .inkSoft

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .scaledFont(size: 10, weight: .bold, relativeTo: .caption)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(text)
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(tint.opacity(0.14), in: Capsule())
    }
}

/// Recipe artwork in a rounded tile; recipes without art get a category gradient with emoji.
struct RecipeThumbnail: View {
    let recipe: Recipe
    var size: CGFloat = 44

    var body: some View {
        RecipeArtwork(recipe: recipe, cornerRadius: size * 0.24, emojiSize: size * 0.5)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Illustration filling whatever frame it gets, or a gradient fallback.
struct RecipeArtwork: View {
    let recipe: Recipe
    var cornerRadius: CGFloat = Theme.cornerRadius
    var emojiSize: CGFloat = 64

    var body: some View {
        if let name = Illustration.recipe(recipe) {
            IllustrationTile(name: name, cornerRadius: cornerRadius)
        } else {
            CategoryArtwork(category: recipe.category, cornerRadius: cornerRadius, emojiSize: emojiSize)
        }
    }
}

/// Category gradient with a big emoji and a soft highlight; used where no illustration exists.
struct CategoryArtwork: View {
    let category: RecipeCategory
    var cornerRadius: CGFloat = Theme.cornerRadius
    var emojiSize: CGFloat = 64

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(category.gradient)
            .overlay(alignment: .topLeading) {
                Circle()
                    .fill(Color.white.opacity(0.18))
                    .scaleEffect(0.9)
                    .offset(x: -emojiSize * 0.4, y: -emojiSize * 0.4)
            }
            .overlay {
                Text(category.emoji)
                    .font(.system(size: emojiSize))
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 3)
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct TagChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.footnote, design: .rounded, weight: .semibold))
            .foregroundStyle(Color.olive)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.olive.opacity(0.12), in: Capsule())
    }
}

/// Colourful category capsule: emoji + name; filled with the category gradient when selected.
struct CategoryChip: View {
    let title: String
    let emoji: String
    let tint: Color
    var gradient: LinearGradient?
    var isSelected = false
    var emojiSize: CGFloat = 16

    var body: some View {
        HStack(spacing: 6) {
            Text(emoji)
                .scaledFont(size: emojiSize, relativeTo: .subheadline)
            Text(title)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(isSelected ? Color.white : Color.ink)
        .padding(.horizontal, 14)
        .frame(minHeight: 40)
        .background {
            if isSelected, let gradient {
                Capsule().fill(gradient)
            } else if isSelected {
                Capsule().fill(tint)
            } else {
                Capsule().fill(tint.opacity(0.13))
            }
        }
        .overlay(Capsule().strokeBorder(tint.opacity(isSelected ? 0 : 0.25), lineWidth: 1))
        .contentShape(Capsule())
        .expandedHitArea(2, edges: .vertical)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension RecipeCategory {
    var symbolName: String {
        switch self {
        case .kahvalti: return "sun.horizon.fill"
        case .corba: return "mug.fill"
        case .anaYemek: return "fork.knife"
        case .salata: return "leaf.fill"
        case .makarna: return "frying.pan.fill"
        case .atistirmalik: return "popcorn.fill"
        case .tatli: return "birthday.cake.fill"
        case .icecek: return "cup.and.saucer.fill"
        }
    }
}

extension Difficulty {
    var symbolName: String {
        switch self {
        case .easy: return "leaf.fill"
        case .medium: return "flame.fill"
        case .hard: return "bolt.fill"
        }
    }

    var tint: Color {
        switch self {
        case .easy: return .olive
        case .medium: return .amber
        case .hard: return .tomato
        }
    }
}

extension InventoryItem {
    /// "2 L", or nil when the amount is unknown (never invented).
    var quantityText: String? { QuantityFormatter.format(quantity, unit) }
}

extension ShoppingItem {
    var quantityText: String? { QuantityFormatter.format(quantity, unit) }
}

extension RecipeIngredient {
    var amountText: String? {
        let amount = QuantityFormatter.format(quantity, unit)
        switch (amount, note) {
        case let (amount?, note?): return "\(amount) (\(note))"
        case let (amount?, nil): return amount
        case let (nil, note?): return note
        case (nil, nil): return nil
        }
    }
}
