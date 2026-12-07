import NeYesemCore
import SwiftUI

/// Small reusable pieces shared across screens.

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.tomato)
                .frame(width: 76, height: 76)
                .background(Color.tomato.opacity(0.12), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            Text(title)
                .font(.display(22))
                .foregroundStyle(Color.ink)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(maxWidth: 240)
                    .padding(.top, 4)
            }
        }
        .padding(.vertical, 32)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
    }
}

/// Small uppercase heading used above content blocks.
struct SectionHeading: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.display(20))
                .foregroundStyle(Color.ink)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(trailing ?? "")
        .accessibilityAddTraits(.isHeader)
    }
}

/// "Hepsi dolabında" in olive, or what is missing in tomato.
struct AvailabilityBadge: View {
    let match: RecipeMatch

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: match.missing.isEmpty ? "checkmark.circle.fill" : "cart.badge.plus")
                .font(.caption2.weight(.bold))
            Text(text)
                .font(.system(.caption, design: .rounded, weight: .bold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(color.opacity(0.12), in: Capsule())
    }

    private var color: Color { match.missing.isEmpty ? .olive : .tomato }

    private var text: String {
        guard match.missing.count == 1, let missing = match.missing.first else { return match.summaryText }
        return "\(match.summaryText): \(missing.displayName)"
    }
}

struct RecipeRow: View {
    let match: RecipeMatch

    var body: some View {
        HStack(spacing: 14) {
            RecipeThumbnail(recipe: match.recipe)
            VStack(alignment: .leading, spacing: 5) {
                Text(match.recipe.title)
                    .font(.display(18))
                    .foregroundStyle(Color.ink)
                RecipeMeta(recipe: match.recipe)
                AvailabilityBadge(match: match)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// "15 dk · Kolay · Kahvaltı"
struct RecipeMeta: View {
    let recipe: Recipe

    var body: some View {
        Text("\(recipe.cookingTimeMinutes) dk · \(recipe.difficulty.displayName) · \(recipe.category.displayName)")
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(Color.inkSoft)
            .lineLimit(1)
    }
}

/// Vibrant block in the recipe's category colour with the category's food symbol.
struct RecipeThumbnail: View {
    let recipe: Recipe
    var size: CGFloat = 60

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
            .fill(recipe.category.tint)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: recipe.category.symbolName)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .overlay(alignment: .topTrailing) {
                if recipe.isAiGenerated {
                    Circle()
                        .fill(Color.amber)
                        .frame(width: size * 0.2, height: size * 0.2)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                        .offset(x: 3, y: -3)
                }
            }
            .accessibilityHidden(true)
    }
}

struct TagChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.caption, design: .rounded, weight: .bold))
            .foregroundStyle(Color.olive)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.olive.opacity(0.14), in: Capsule())
    }
}

extension RecipeCategory {
    var symbolName: String {
        switch self {
        case .kahvalti: return "sun.horizon.fill"
        case .corba: return "takeoutbag.and.cup.and.straw.fill"
        case .anaYemek: return "fork.knife"
        case .salata: return "leaf.fill"
        case .makarna: return "frying.pan.fill"
        case .atistirmalik: return "popcorn.fill"
        case .tatli: return "birthday.cake.fill"
        case .icecek: return "cup.and.saucer.fill"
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
