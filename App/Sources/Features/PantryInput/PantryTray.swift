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
    var amountText: String { QuantityFormatter.format(quantity, unit) ?? "" }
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

/// The tray list with − amount + steppers. Shows a friendly hint while empty.
struct PantryTrayList: View {
    let tray: PantryTray
    let emptyHint: String
    let onStep: (UUID, Double) -> Void
    let onRemove: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(
                title: String(localized: "Eklenecekler"),
                trailing: tray.isEmpty ? nil : String(localized: "\(tray.count) ürün"),
                symbol: "tray.full.fill",
                tint: .olive
            )
            if tray.isEmpty {
                Text(emptyHint)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color.well, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
                    .accessibilityIdentifier("tray_empty")
            } else {
                ForEach(tray.items) { item in
                    PantryTrayRow(
                        item: item,
                        onMinus: { onStep(item.id, -1) },
                        onPlus: { onStep(item.id, 1) },
                        onRemove: { onRemove(item.id) }
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: tray)
    }
}

private struct PantryTrayRow: View {
    let item: PantryTrayItem
    let onMinus: () -> Void
    let onPlus: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            IngredientThumbnail(normalizedName: item.name, category: item.category, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayName)
                    .font(.display(18))
                    .foregroundStyle(Color.ink)
                    .lineLimit(2)
                Text(item.category.displayName.localizedKey)
                    .font(.caption)
                    .foregroundStyle(Color.inkSoft)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 4)
            HStack(spacing: 0) {
                stepButton("minus", label: String(localized: "\(item.displayName) azalt"), id: "tray_minus_\(item.slug)", action: onMinus)
                Text(item.amountText)
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.tomato)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(minWidth: 52)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("tray_amount_\(item.slug)")
                stepButton("plus", label: String(localized: "\(item.displayName) artır"), id: "tray_plus_\(item.slug)", action: onPlus)
            }
            .background(Color.tomato.opacity(0.1), in: Capsule())
        }
        .padding(12)
        .cardSurface()
        .contextMenu {
            Button(role: .destructive, action: onRemove) {
                Label("Listeden çıkar", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tray_item_\(item.slug)")
        .accessibilityAction(named: "Listeden çıkar", onRemove)
    }

    private func stepButton(_ symbol: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.tomato)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(item.amountText)
        .accessibilityIdentifier(id)
    }
}

/// Bottom bar: "Dolaba ekle · N ürün".
struct PantryTrayCommitBar: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(count == 0 ? "Dolaba ekle" : "Dolaba ekle · \(count) ürün", systemImage: "checkmark")
        }
        .buttonStyle(PrimaryButtonStyle(color: count > 0 ? .olive : .inkSoft))
        .disabled(count == 0)
        .accessibilityIdentifier("tray_commit")
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Color.paper.ignoresSafeArea())
    }
}
