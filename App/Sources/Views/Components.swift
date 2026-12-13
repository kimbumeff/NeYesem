import NeYesemCore
import SwiftUI

/// Small model helpers shared across screens. The v1 pill/gradient components that lived here
/// (EmptyStateView, SectionHeading, AvailabilityBadge, RecipeRow, MetaPill, CategoryChip ...)
/// were replaced by the v2 design system: `RuledRecipeRow`, `SectionHeader`, `Rule`, `PlateImage`.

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
    var quantityText: String? { LocalizedQuantity.format(quantity, unit) }
}

extension ShoppingItem {
    var quantityText: String? { LocalizedQuantity.format(quantity, unit) }
}

extension RecipeIngredient {
    var amountText: String? {
        let amount = LocalizedQuantity.format(quantity, unit)
        switch (amount, displayNote) {
        case let (amount?, note?): return "\(amount) (\(note))"
        case let (amount?, nil): return amount
        case let (nil, note?): return note
        case (nil, nil): return nil
        }
    }
}
