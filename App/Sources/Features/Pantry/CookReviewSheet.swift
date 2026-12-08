import NeYesemCore
import SwiftUI

/// "Pişirdim": shows what cooking the recipe takes from the pantry before anything changes.
/// Automatic deductions are listed; items that could not be worked out get a stepper (or a
/// "Bitti" switch when the amount is unknown). "Dolaptan düş" applies it and logs the dish.
struct CookReviewSheet: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AppAnalytics.self) private var analytics
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe
    /// Called after the dish was saved (with or without deducting).
    let onFinished: () -> Void

    @State private var servings: Int
    /// Manual check item id → what is left, in the item's unit (0 = used up).
    @State private var manualRemaining: [UUID: Double] = [:]

    init(recipe: Recipe, onFinished: @escaping () -> Void) {
        self.recipe = recipe
        self.onFinished = onFinished
        _servings = State(initialValue: max(1, recipe.servings))
    }

    private static let servingRange = 1...12

    private var plan: CookDeductionPlan {
        CookDeductionPlanner.plan(for: recipe, servings: servings, inventory: store.inventory)
    }

    private struct ManualEntry: Identifiable {
        let check: ManualCheck
        let item: InventoryItem
        var id: UUID { item.id }
    }

    /// Manual checks once per pantry item, with the item as it is now.
    private func manualItems(_ plan: CookDeductionPlan) -> [ManualEntry] {
        var seen = Set<UUID>()
        return plan.manualChecks.compactMap { check -> ManualEntry? in
            guard seen.insert(check.itemId).inserted,
                  let item = store.inventory.first(where: { $0.id == check.itemId }) else { return nil }
            return ManualEntry(check: check, item: item)
        }
    }

    var body: some View {
        let current = self.plan
        let manual = manualItems(current)
        NavigationStack {
            List {
                servingsSection
                if current.isEmpty {
                    emptySection
                } else {
                    if !current.deductions.isEmpty {
                        deductionSection(current)
                    }
                    if !manual.isEmpty {
                        manualSection(manual)
                    }
                }
            }
            .readableContentWidth()
            .paperBackground()
            .navigationTitle("Afiyet olsun!")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                        .foregroundStyle(Color.ink)
                }
            }
            .safeAreaInset(edge: .bottom) { actions(current).readableContentWidth() }
        }
    }

    // MARK: Sections

    private var servingsSection: some View {
        Section {
            Stepper(value: $servings, in: Self.servingRange) {
                HStack {
                    Text("Kaç kişilik pişirdin?")
                        .foregroundStyle(Color.ink)
                    Spacer()
                    Text("\(servings) kişilik")
                        .monospacedDigit()
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .accessibilityIdentifier("cook_servings")
        } header: {
            Text(recipe.title)
                .textCase(nil)
        }
        .listRowBackground(Color.card)
    }

    private var emptySection: some View {
        Section {
            Text("Bu tarifin malzemeleri dolabında kayıtlı değil. Yine de pişirdiklerine ekleyebilirsin.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .listRowBackground(Color.card)
    }

    private func deductionSection(_ plan: CookDeductionPlan) -> some View {
        let removals = Set(plan.removals)
        return Section {
            ForEach(Array(plan.deductions.enumerated()), id: \.offset) { _, deduction in
                deductionRow(deduction, usedUp: removals.contains(deduction.itemId) && deduction.remaining <= 0)
            }
        } header: {
            Text("Dolabından düşülecek")
                .textCase(nil)
        }
        .listRowBackground(Color.card)
    }

    private func deductionRow(_ deduction: PantryDeduction, usedUp: Bool) -> some View {
        HStack(spacing: 12) {
            IngredientThumbnail(
                normalizedName: TextNormalizer.normalizeIngredient(deduction.itemName),
                category: CategoryGuesser.guess(deduction.itemName),
                size: 34
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(deduction.itemName)
                    .foregroundStyle(Color.ink)
                Text("−" + (QuantityFormatter.format(deduction.amount, deduction.unit) ?? ""))
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.tomato)
            }
            Spacer()
            Text(usedUp ? String(localized: "Bitecek")
                 : String(localized: "Kalan: \(QuantityFormatter.format(deduction.remaining, deduction.unit) ?? "")"))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(usedUp ? Color.amber : Color.inkSoft)
        }
        .accessibilityElement(children: .combine)
    }

    private func manualSection(_ manual: [ManualEntry]) -> some View {
        Section {
            ForEach(manual) { entry in
                manualRow(entry.check, item: entry.item)
            }
        } header: {
            Text("Elle kontrol et")
                .textCase(nil)
        } footer: {
            Text("Bu ürünlerin ne kadar kullanıldığını hesaplayamadık. Kalanı sen ayarla.")
        }
        .listRowBackground(Color.card)
    }

    @ViewBuilder
    private func manualRow(_ check: ManualCheck, item: InventoryItem) -> some View {
        let reason = check.reason == .incompatibleUnits
            ? String(localized: "Birimler uyuşmuyor") : String(localized: "Miktar bilinmiyor")
        if let quantity = item.quantity {
            let left = manualRemaining[item.id] ?? quantity
            Stepper(onIncrement: {
                adjust(item, by: 1, current: left)
            }, onDecrement: {
                adjust(item, by: -1, current: left)
            }) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayName)
                        .foregroundStyle(Color.ink)
                    Text(left <= 0 ? String(localized: "Bitti")
                         : String(localized: "Kalan: \(QuantityFormatter.format(left, item.unit) ?? "")"))
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(left <= 0 ? Color.amber : Color.inkSoft)
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .accessibilityIdentifier("cook_manual_\(Illustration.slug(item.displayName))")
        } else {
            Toggle(isOn: Binding(
                get: { manualRemaining[item.id] == 0 },
                set: { manualRemaining[item.id] = $0 ? 0 : nil }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(item.displayName) bitti")
                        .foregroundStyle(Color.ink)
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .tint(Color.olive)
            .accessibilityIdentifier("cook_manual_\(Illustration.slug(item.displayName))")
        }
    }

    private func adjust(_ item: InventoryItem, by steps: Double, current: Double) {
        let portion = DefaultPortions.step(for: item.normalizedName, category: item.category, unit: item.unit)
        let next = DefaultPortions.applying(steps * portion.step, to: current)
        manualRemaining[item.id] = max(0, next)
    }

    // MARK: Actions

    private func actions(_ plan: CookDeductionPlan) -> some View {
        VStack(spacing: 10) {
            Button {
                finish(deducting: !plan.isEmpty, plan: plan)
            } label: {
                Label(plan.isEmpty ? "Pişirdiklerime ekle" : "Dolaptan düş", systemImage: "checkmark")
            }
            .buttonStyle(PrimaryButtonStyle(color: .olive))
            .accessibilityIdentifier("cook_apply")

            if !plan.isEmpty {
                Button("Dolaba dokunma, sadece kaydet") {
                    finish(deducting: false, plan: plan)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.inkSoft)
                .frame(minHeight: 44)
                .accessibilityIdentifier("cook_log_only")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Color.paper.opacity(0.96))
    }

    private func finish(deducting: Bool, plan: CookDeductionPlan) {
        if deducting {
            store.applyCook(plan, recipe: recipe, servings: servings, manualRemaining: manualRemaining)
        } else {
            store.logCooked(recipe, servings: servings)
        }
        analytics.log(.recipeCooked(id: recipe.id))
        dismiss()
        onFinished()
    }
}
