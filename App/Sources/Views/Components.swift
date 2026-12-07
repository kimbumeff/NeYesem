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
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(Color.inkSoft)
                .padding(.bottom, 6)
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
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
    }
}

/// Section title above content blocks, with an optional trailing note.
struct SectionHeading: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(trailing ?? "")
        .accessibilityAddTraits(.isHeader)
    }
}

/// "Hepsi dolabında" in green, or what is missing in the accent colour.
struct AvailabilityBadge: View {
    let match: RecipeMatch

    var body: some View {
        Label {
            Text(text).lineLimit(1)
        } icon: {
            Image(systemName: match.missing.isEmpty ? "checkmark.circle.fill" : "circle.dashed")
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(color)
        .labelStyle(.titleAndIcon)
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
            RecipeThumbnail(recipe: match.recipe, size: 64)
            VStack(alignment: .leading, spacing: 3) {
                Text(match.recipe.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.ink)
                RecipeMeta(recipe: match.recipe)
                AvailabilityBadge(match: match)
                    .padding(.top, 2)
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
        Text("\(recipe.cookingTimeMinutes) dk · \(recipe.difficulty.displayName) · \(recipe.category.displayName)")
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(Color.inkSoft)
            .lineLimit(1)
    }
}

/// Small category icon: tinted symbol on a soft square (Settings / Reminders style).
struct RecipeThumbnail: View {
    let recipe: Recipe
    var size: CGFloat = 44

    var body: some View {
        if let name = Illustration.recipe(recipe) {
            IllustrationTile(name: name, cornerRadius: size * 0.22)
                .frame(width: size, height: size)
        } else {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(recipe.category.tint.opacity(0.14))
                .frame(width: size, height: size)
                .overlay {
                    Image(systemName: recipe.category.symbolName)
                        .font(.system(size: size * 0.44, weight: .medium))
                        .foregroundStyle(recipe.category.tint)
                }
                .accessibilityHidden(true)
        }
    }
}

struct TagChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.footnote.weight(.medium))
            .foregroundStyle(Color.olive)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.olive.opacity(0.1), in: Capsule())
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
