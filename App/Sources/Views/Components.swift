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
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(message)
        } actions: {
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}

struct RecipeRow: View {
    let match: RecipeMatch

    var body: some View {
        HStack(spacing: 12) {
            RecipeThumbnail(category: match.recipe.category)
            VStack(alignment: .leading, spacing: 4) {
                Text(match.recipe.title)
                    .font(.headline)
                HStack(spacing: 8) {
                    Label("\(match.recipe.cookingTimeMinutes) dk", systemImage: "clock")
                    Text(match.recipe.difficulty.displayName)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                Text(match.summaryText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(match.missing.isEmpty ? Color.green : Color.orange)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

struct RecipeThumbnail: View {
    let category: RecipeCategory
    var size: CGFloat = 52

    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Color.accentColor.opacity(0.15))
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: category.symbolName)
                    .font(.system(size: size * 0.42))
                    .foregroundStyle(Color.accentColor)
            }
            .accessibilityHidden(true)
    }
}

struct TagChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.accentColor.opacity(0.12), in: Capsule())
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
