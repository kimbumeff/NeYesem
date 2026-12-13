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
    /// "Nasıldı?": the verdict saved with the dish (prefilled with an earlier one).
    @State private var rating: RecipeRating?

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
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s6) {
                    servingsBlock
                    ratingBlock
                    if current.isEmpty {
                        Text("Bu tarifin malzemeleri dolabında kayıtlı değil. Yine de pişirdiklerine ekleyebilirsin.")
                            .typeStyle(.reading)
                            .foregroundStyle(Color.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        if !current.deductions.isEmpty {
                            deductionBlock(current)
                        }
                        if !manual.isEmpty {
                            manualBlock(manual)
                        }
                    }
                }
                .screenMargin()
                .padding(.vertical, Space.s4)
            }
            .readableContentWidth()
            .scrollContentBackground(.hidden)
            .background(Color.raised.ignoresSafeArea())
            .navigationTitle("Afiyet olsun!")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) { actions(current).readableContentWidth() }
            .onAppear { rating = store.rating(for: recipe) }
        }
        .presentationBackground(Color.raised)
    }

    // MARK: Blocks

    /// Section kicker that VoiceOver and UI tests read in its original case ("Dolabından düşülecek").
    private func blockHeader(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Rule(.section)
            Kicker(title)
                .accessibilityLabel(Text(verbatim: title))
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var servingsBlock: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text(verbatim: recipe.displayTitle)
                .typeStyle(.title2)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            blockHeader(String(appLocalized: "Kaç kişilik pişirdin?"))
            QuantityStepper(
                value: $servings,
                in: Self.servingRange,
                unit: String(appLocalized: "kişi"),
                label: String(appLocalized: "Kaç kişilik pişirdin?")
            )
            .accessibilityIdentifier("cook_servings")
        }
    }

    /// "Nasıldı?" Beğendim / Beğenmedim; tapping the chosen one again clears it.
    private var ratingBlock: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            blockHeader(String(appLocalized: "Nasıldı?"))
            HStack(spacing: Space.s2) {
                SelectableChip(title: String(appLocalized: "Beğendim"), isSelected: rating == .liked, fill: true) {
                    rating = rating == .liked ? nil : .liked
                }
                .accessibilityIdentifier("cook_rate_liked")
                SelectableChip(title: String(appLocalized: "Beğenmedim"), isSelected: rating == .disliked, fill: true) {
                    rating = rating == .disliked ? nil : .disliked
                }
                .accessibilityIdentifier("cook_rate_disliked")
            }
            .sensoryFeedback(.selection, trigger: rating)
        }
    }

    private func deductionBlock(_ plan: CookDeductionPlan) -> some View {
        let removals = Set(plan.removals)
        return VStack(alignment: .leading, spacing: 0) {
            blockHeader(String(appLocalized: "Dolabından düşülecek"))
                .padding(.bottom, Space.s2)
            ForEach(Array(plan.deductions.enumerated()), id: \.offset) { _, deduction in
                deductionRow(deduction, usedUp: removals.contains(deduction.itemId) && deduction.remaining <= 0)
                Rule(.hair)
            }
        }
    }

    /// "Yumurta        6 adet → 4 adet" or "… bitecek" in mustard.
    private func deductionRow(_ deduction: PantryDeduction, usedUp: Bool) -> some View {
        let before: String = LocalizedQuantity.format(deduction.remaining + deduction.amount, deduction.unit) ?? ""
        let after: String = LocalizedQuantity.format(deduction.remaining, deduction.unit) ?? ""
        return HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
            PlateImage(ingredient: TextNormalizer.normalizeIngredient(deduction.itemName), size: .xs)
                .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[VerticalAlignment.center] }
            Text(verbatim: deduction.itemName)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Space.s2)
            if usedUp {
                Text("Bitecek")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.mustard)
            } else {
                Text(verbatim: "\(before) → \(after)")
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.vertical, Theme.rowPadding)
        .frame(minHeight: Theme.minRowHeight)
        .accessibilityElement(children: .combine)
    }

    private func manualBlock(_ manual: [ManualEntry]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            blockHeader(String(appLocalized: "Elle kontrol et"))
            Text("Bu ürünlerin ne kadar kullanıldığını hesaplayamadık. Kalanı sen ayarla.")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, Space.s2)
            ForEach(manual) { entry in
                manualRow(entry.check, item: entry.item)
                Rule(.hair)
            }
        }
    }

    @ViewBuilder
    private func manualRow(_ check: ManualCheck, item: InventoryItem) -> some View {
        let reason = check.reason == .incompatibleUnits
            ? String(appLocalized: "Birimler uyuşmuyor") : String(appLocalized: "Miktar bilinmiyor")
        if let quantity = item.quantity {
            let left = manualRemaining[item.id] ?? quantity
            HStack(alignment: .center, spacing: Space.s3) {
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text(verbatim: IngredientNames.displayStored(item.displayName))
                        .typeStyle(.body)
                        .foregroundStyle(Color.ink)
                    Text(left <= 0 ? String(appLocalized: "Bitti")
                         : String(appLocalized: "Kalan: \(LocalizedQuantity.format(left, item.unit) ?? "")"))
                        .typeStyle(.meta)
                        .foregroundStyle(left <= 0 ? Color.mustard : Color.inkSoft)
                    Text(verbatim: reason)
                        .typeStyle(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
                Spacer(minLength: Space.s2)
                Button {
                    adjust(item, by: -1, current: left)
                } label: {
                    Image(systemName: "minus")
                }
                .buttonStyle(IconButtonStyle())
                .disabled(left <= 0)
                .accessibilityLabel(Text("Azalt"))
                Button {
                    adjust(item, by: 1, current: left)
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(IconButtonStyle())
                .accessibilityLabel(Text("Artır"))
            }
            .padding(.vertical, Theme.rowPadding)
            .accessibilityElement(children: .combine)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: adjust(item, by: 1, current: left)
                case .decrement: adjust(item, by: -1, current: left)
                @unknown default: break
                }
            }
            .accessibilityIdentifier("cook_manual_\(Illustration.slug(item.displayName))")
        } else {
            Toggle(isOn: Binding(
                get: { manualRemaining[item.id] == 0 },
                set: { manualRemaining[item.id] = $0 ? 0 : nil }
            )) {
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text("\(IngredientNames.displayStored(item.displayName)) bitti")
                        .typeStyle(.body)
                        .foregroundStyle(Color.ink)
                    Text(verbatim: reason)
                        .typeStyle(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .tint(Color.cobalt)
            .frame(minHeight: Theme.minRowHeight)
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
        VStack(spacing: 0) {
            Rule(.hair)
            VStack(alignment: .leading, spacing: Space.s2) {
                Button(plan.isEmpty ? "Pişirdiklerime ekle" : "Dolaptan düş") {
                    finish(deducting: !plan.isEmpty, plan: plan)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("cook_apply")

                if !plan.isEmpty {
                    Button("Dolaba dokunma, sadece kaydet") {
                        finish(deducting: false, plan: plan)
                    }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("cook_log_only")
                }
            }
            .screenMargin()
            .padding(.vertical, Space.s4)
        }
        .background(Color.raised.ignoresSafeArea())
    }

    private func finish(deducting: Bool, plan: CookDeductionPlan) {
        store.rate(recipe, rating)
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
