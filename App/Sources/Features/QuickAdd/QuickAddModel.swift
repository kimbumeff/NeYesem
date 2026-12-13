import NeYesemCore
import SwiftUI

/// A product offered as a one-tap tile on the quick-add screen.
struct QuickProduct: Identifiable, Hashable, Sendable {
    /// Lowercase Turkish product name ("sivri biber"); also the artwork lookup key.
    let name: String
    let category: FoodCategory

    var id: String { name }
    var displayName: String { TextNormalizer.capitalizedTurkish(name) }
    /// "sivri-biber" — used in accessibility identifiers.
    var slug: String { Illustration.slug(name) }
}

/// Shelves of common products, shown as filter chips.
enum QuickAddShelf: String, CaseIterable, Identifiable, Sendable {
    case produce
    case dairy
    case meat
    case pantry

    var id: String { rawValue }

    var title: String {
        switch self {
        case .produce: return String(appLocalized: "Meyve & sebze")
        case .dairy: return String(appLocalized: "Süt & kahvaltı")
        case .meat: return String(appLocalized: "Et & balık")
        case .pantry: return String(appLocalized: "Kiler")
        }
    }
}

/// Curated everyday products per shelf. Produce comes from the illustration set, artwork first.
@MainActor
enum QuickAddCatalog {
    static let dairyNames: [String] = [
        "süt", "yoğurt", "yumurta", "beyaz peynir", "kaşar peyniri", "tereyağı", "zeytin", "bal",
        "ekmek", "süzme yoğurt", "ayran", "kefir", "lor", "labne", "krema", "kaymak", "reçel",
        "tahin", "pekmez",
    ]

    static let meatNames: [String] = [
        "kıyma", "tavuk", "tavuk but", "sucuk", "balık", "ton balığı", "tavuk göğsü", "kuşbaşı",
        "hindi", "köfte", "pastırma", "salam", "sosis", "somon", "hamsi",
    ]

    static let pantryNames: [String] = [
        "un", "şeker", "makarna", "pirinç", "bulgur", "kırmızı mercimek", "nohut", "kuru fasulye",
        "şehriye", "irmik", "yulaf", "sıvı yağ", "zeytinyağı", "domates salçası", "biber salçası",
        "pul biber", "kimyon", "tuz", "karabiber", "yeşil mercimek", "maya", "kabartma tozu",
        "sirke", "çay", "kahve",
    ]

    static func products(on shelf: QuickAddShelf) -> [QuickProduct] {
        switch shelf {
        case .produce:
            let withArt = Illustration.availableProduce
            let rest = Illustration.produceNames.filter { !withArt.contains($0) }
            // Fresh herbs ("nane", "kekik") belong with produce here, not with dried spices.
            return (withArt + rest).map { QuickProduct(name: $0, category: .sebzeMeyve) }
        case .dairy:
            return guessed(dairyNames)
        case .meat:
            return guessed(meatNames)
        case .pantry:
            return guessed(pantryNames)
        }
    }

    /// Every shelf in order, each product once.
    static var allProducts: [QuickProduct] {
        var seen = Set<String>()
        return QuickAddShelf.allCases
            .flatMap { products(on: $0) }
            .filter { seen.insert($0.id).inserted }
    }

    private static func guessed(_ names: [String]) -> [QuickProduct] {
        names.map { QuickProduct(name: $0, category: CategoryGuesser.guess($0)) }
    }
}

/// One picked product and how much of it, in the unit chosen automatically on the first tap.
struct QuickSelection: Identifiable, Hashable, Sendable {
    let product: QuickProduct
    let portion: DefaultPortion
    let quantity: Double

    var id: String { product.id }
    var amountText: String { LocalizedQuantity.format(quantity, portion.unit) ?? portion.localizedStepText }

    /// Copy moved by `steps` portions (negative to remove), never below zero.
    func moved(by steps: Double) -> QuickSelection {
        QuickSelection(
            product: product,
            portion: portion,
            quantity: DefaultPortions.applying(steps * portion.step, to: quantity)
        )
    }
}

/// Everything picked on the quick-add screen, in the order it was first tapped. Immutable:
/// every change returns a new cart.
struct QuickAddCart: Equatable, Sendable {
    let selections: [QuickSelection]

    init(selections: [QuickSelection] = []) {
        self.selections = selections
    }

    var isEmpty: Bool { selections.isEmpty }
    var count: Int { selections.count }

    func selection(for product: QuickProduct) -> QuickSelection? {
        selections.first { $0.id == product.id }
    }

    /// One more portion; the first tap adds one portion in `portion`'s unit.
    func adding(_ product: QuickProduct, portion: DefaultPortion) -> QuickAddCart {
        guard selection(for: product) != nil else {
            return QuickAddCart(selections: selections + [QuickSelection(product: product, portion: portion, quantity: portion.step)])
        }
        return QuickAddCart(selections: selections.map { $0.id == product.id ? $0.moved(by: 1) : $0 })
    }

    /// One portion less; reaching zero drops the product from the cart.
    func removing(_ product: QuickProduct) -> QuickAddCart {
        let updated = selections
            .map { $0.id == product.id ? $0.moved(by: -1) : $0 }
            .filter { $0.quantity > 0 }
        return QuickAddCart(selections: updated)
    }

    var additions: [PantryAddition] {
        selections.map {
            PantryAddition(name: $0.product.name, quantity: $0.quantity, unit: $0.portion.unit, category: $0.product.category)
        }
    }

    /// "Sivri biber 2 adet · Süt 1 L"
    var summary: String {
        selections.map { "\(IngredientNames.displayStored($0.product.displayName)) \($0.amountText)" }.joined(separator: " · ")
    }
}
