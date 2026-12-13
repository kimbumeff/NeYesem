import NeYesemCore
import SwiftUI

/// One product waiting in the tray (barcode or voice input) before "Dolaba ekle".
struct PantryTrayItem: Identifiable, Hashable, Sendable {
    let id: UUID
    /// Canonical lowercase name ("süt").
    let name: String
    let quantity: Double
    let unit: MeasureUnit
    /// How much one "+" adds: a whole package for scanned products, a default portion otherwise.
    let step: Double
    let category: FoodCategory

    init(id: UUID = UUID(), name: String, quantity: Double, unit: MeasureUnit, step: Double, category: FoodCategory) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.step = step > 0 ? step : 1
        self.category = category
    }

    /// Unknown amounts start at one default portion ("Süt" → 1 L, "Domates" → 1 adet).
    init(name: String, quantity: Double?, unit: MeasureUnit?, category: FoodCategory) {
        let portion = DefaultPortions.step(for: name, category: category, unit: unit)
        if let quantity, quantity > 0, quantity.isFinite {
            self.init(name: name, quantity: quantity, unit: unit ?? portion.unit, step: portion.step, category: category)
        } else {
            self.init(name: name, quantity: portion.step, unit: portion.unit, step: portion.step, category: category)
        }
    }

    /// A scanned package: "+" adds one more of the same package.
    init(package match: BarcodePantryMatch) {
        if let quantity = match.quantity, let unit = match.unit, quantity > 0 {
            self.init(name: match.name, quantity: quantity, unit: unit, step: quantity, category: match.category)
        } else {
            self.init(name: match.name, quantity: nil, unit: nil, category: match.category)
        }
    }

    var displayName: String { TextNormalizer.capitalizedTurkish(name) }
    var amountText: String { LocalizedQuantity.format(quantity, unit) ?? "" }
    var slug: String { Illustration.slug(name) }

    func withQuantity(_ newQuantity: Double) -> PantryTrayItem {
        PantryTrayItem(id: id, name: name, quantity: newQuantity, unit: unit, step: step, category: category)
    }
}

/// Immutable list of tray items; every change returns a new tray.
struct PantryTray: Equatable, Sendable {
    let items: [PantryTrayItem]

    init(items: [PantryTrayItem] = []) {
        self.items = items
    }

    var isEmpty: Bool { items.isEmpty }
    var count: Int { items.count }

    /// Adds, or sums into an existing entry with the same name and unit (scanning a second
    /// carton of milk makes "Süt 2 L").
    func adding(_ item: PantryTrayItem) -> PantryTray {
        guard let existing = items.first(where: { $0.name == item.name && $0.unit == item.unit }) else {
            return PantryTray(items: items + [item])
        }
        let total = DefaultPortions.applying(item.quantity, to: existing.quantity)
        return PantryTray(items: items.map { $0.id == existing.id ? existing.withQuantity(total) : $0 })
    }

    func adding(_ newItems: [PantryTrayItem]) -> PantryTray {
        newItems.reduce(self) { $0.adding($1) }
    }

    /// Moves one item by `steps` of its step; reaching zero removes it.
    func stepping(_ id: UUID, by steps: Double) -> PantryTray {
        let updated = items.compactMap { item -> PantryTrayItem? in
            guard item.id == id else { return item }
            let next = DefaultPortions.applying(steps * item.step, to: item.quantity)
            return next > 0 ? item.withQuantity(next) : nil
        }
        return PantryTray(items: updated)
    }

    func removing(_ id: UUID) -> PantryTray {
        PantryTray(items: items.filter { $0.id != id })
    }

    var additions: [PantryAddition] {
        items.map { PantryAddition(name: $0.name, quantity: $0.quantity, unit: $0.unit, category: $0.category) }
    }
}

// MARK: - Views

/// The tray (pantry-input.md E): "EKLENECEKLER · 2" kicker, then ruled rows with a 40pt plate,
/// name, amount and `[ − | + ]`. Shows a quiet hint while empty.
struct PantryTrayList: View {
    let tray: PantryTray
    let emptyHint: String
    let onStep: (UUID, Double) -> Void
    let onRemove: (UUID) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            SectionHeader(String(appLocalized: "Eklenecekler"), count: tray.isEmpty ? nil : tray.count)
            if tray.isEmpty {
                Text(emptyHint)
                    .typeStyle(.reading)
                    .foregroundStyle(Color.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, Space.s2)
                    .accessibilityIdentifier("tray_empty")
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(tray.items) { item in
                        PantryTrayRow(
                            item: item,
                            onMinus: { onStep(item.id, -1) },
                            onPlus: { onStep(item.id, 1) },
                            onRemove: { onRemove(item.id) }
                        )
                        .transition(rowTransition)
                    }
                }
            }
        }
        .motion(.settle, value: tray)
    }

    /// Rows settle in from `Motion.settleDrop` above; opacity only under Reduce Motion.
    private var rowTransition: AnyTransition {
        reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: .offset(y: -Motion.settleDrop))
    }
}

private struct PantryTrayRow: View {
    let item: PantryTrayItem
    let onMinus: () -> Void
    let onPlus: () -> Void
    let onRemove: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Space.s2) {
                        nameBlock
                        controls
                    }
                } else {
                    HStack(alignment: .center, spacing: Space.s3) {
                        nameBlock
                        Spacer(minLength: Space.s2)
                        controls
                    }
                }
            }
            .padding(.vertical, Space.s3)
            .frame(minHeight: Theme.minRowHeight)
            Rule(.hair)
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive, action: onRemove) {
                Label("Listeden çıkar", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tray_item_\(item.slug)")
        .accessibilityAction(named: "Listeden çıkar", onRemove)
    }

    private var nameBlock: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            PlateImage(ingredient: item.name, size: .xs)
            VStack(alignment: .leading, spacing: 2) {
                Text(IngredientNames.displayStored(item.displayName))
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.category.displayName.localizedKey)
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var controls: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            ShelfAmountText(text: item.amountText)
                .countTransition(value: item.amountText)
                .accessibilityIdentifier("tray_amount_\(item.slug)")
            ShelfStepper(
                name: item.displayName,
                minusID: "tray_minus_\(item.slug)",
                plusID: "tray_plus_\(item.slug)",
                spokenValue: item.amountText,
                onMinus: onMinus,
                onPlus: onPlus
            )
        }
    }
}

/// Bottom action bar: "Dolaba ekle · N ürün", the screen's single coral button.
struct PantryTrayCommitBar: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Rule(.hair)
            Button(action: action) {
                Text(count == 0 ? "Dolaba ekle" : "Dolaba ekle · \(count) ürün")
                    .countTransition(value: count)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(count == 0)
            .accessibilityIdentifier("tray_commit")
            .padding(.horizontal, Theme.screenMargin)
            .padding(.vertical, Space.s4)
        }
        .background(Color.paper.ignoresSafeArea())
    }
}
