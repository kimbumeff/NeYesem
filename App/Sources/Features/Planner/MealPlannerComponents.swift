import NeYesemCore
import SwiftUI

// Building blocks of `MealPlannerView` (docs/design/screens/planner.md): the settings panel, the
// empty notebook preview, day blocks of the vertical "notebook", slot rows, the missing-items
// paragraph and the Home entry row. No cards: hairlines, Archivo numerals and plates only.

// MARK: - Settings panel

/// "Kaç gün? / Kaç kişilik? / Hangi öğünler?" and the three wishes. Used inline before the first
/// plan and in the settings sheet afterwards.
struct PlannerSetupPanel: View {
    @Binding var options: MealPlanOptions

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stepperRow(
                title: String(appLocalized: "Kaç gün?"),
                binding: Binding(get: { options.days }, set: { options = options.with(days: $0) }),
                range: MealPlanOptions.dayRange,
                identifier: "planner_days"
            )
            Rule(.hair)
            stepperRow(
                title: String(appLocalized: "Kaç kişilik?"),
                binding: Binding(get: { options.servings }, set: { options = options.with(servings: $0) }),
                range: MealPlanOptions.servingsRange,
                identifier: "planner_servings"
            )
            Rule(.hair)
            mealPicker
            Rule(.hair)
            FolioToggleRow(
                String(appLocalized: "Bütçe dostu"),
                detail: String(appLocalized: "Ekonomik tarifler öne çıksın"),
                isOn: Binding(get: { options.budgetFriendly }, set: { options = options.with(budgetFriendly: $0) })
            )
            .accessibilityIdentifier("planner_budget")
            Rule(.hair)
            FolioToggleRow(
                String(appLocalized: "Hafif"),
                detail: String(appLocalized: "Daha az kalorili, hafif tabaklar"),
                isOn: Binding(get: { options.light }, set: { options = options.with(light: $0) })
            )
            .accessibilityIdentifier("planner_light")
            Rule(.hair)
            FolioToggleRow(
                String(appLocalized: "Dolaptakileri öncele"),
                detail: String(appLocalized: "Daha az eksik, daha kısa alışveriş"),
                isOn: Binding(get: { options.preferPantry }, set: { options = options.with(preferPantry: $0) })
            )
            .accessibilityIdentifier("planner_pantry")
        }
    }

    private var mealPicker: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            SectionHeader(String(appLocalized: "Hangi öğünler?"), variant: .inline)
            HStack(spacing: Space.s5) {
                ForEach(MealPlanTime.allCases, id: \.self) { time in
                    let isOn = options.mealTimes.contains(time)
                    // The last selected meal cannot be switched off.
                    let isLastOne = isOn && options.mealTimes.count == 1
                    FolioWord(time.displayName.localizedKey, isSelected: isOn) {
                        options = options.toggling(time)
                    }
                    .disabled(isLastOne)
                    .accessibilityIdentifier("planner_meal_\(time.rawValue)")
                }
            }
        }
        .padding(.vertical, Space.s3)
    }

    private func stepperRow(
        title: String, binding: Binding<Int>, range: ClosedRange<Int>, identifier: String
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s3) {
                stepperTitle(title)
                Spacer(minLength: Space.s2)
                QuantityStepper(value: binding, in: range, label: title)
                    .accessibilityIdentifier(identifier)
            }
            VStack(alignment: .leading, spacing: Space.s2) {
                stepperTitle(title)
                QuantityStepper(value: binding, in: range, label: title)
                    .accessibilityIdentifier(identifier)
            }
        }
        .padding(.vertical, Space.s3)
        .frame(minHeight: Theme.minRowHeight)
    }

    private func stepperTitle(_ title: String) -> some View {
        Kicker(title, color: .ink)
            .accessibilityHidden(true)
    }
}

// MARK: - Empty notebook

/// Before the first plan: faint day numerals with empty ruled lines ("Menün burada belirecek").
struct PlannerEmptyNotebook: View {
    let days: Int

    private static let linesPerDay = 2
    private static let disc: CGFloat = 40

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Kicker(String(appLocalized: "Menün burada belirecek"))
            ForEach(1...max(days, 1), id: \.self) { number in
                HStack(alignment: .top, spacing: Space.s4) {
                    Text(verbatim: "\(number)")
                        .typeStyle(.numeralM)
                        .foregroundStyle(Color.inkSoft.opacity(0.5))
                        .frame(width: Self.disc, height: Self.disc)
                        .background(Circle().strokeBorder(Color.rule, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                    VStack(spacing: Space.s5) {
                        ForEach(0..<Self.linesPerDay, id: \.self) { _ in
                            Rule(.hair)
                        }
                    }
                    .padding(.top, Space.s5)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Menün burada belirecek"))
    }
}

// MARK: - Day block

/// One day (planner.md ②, v3 card): day number in a tomato disc, "PAZARTESİ · 8 ARALIK" kicker
/// with kcal, the AI note in tomato, then the meal rows. Number goes above at accessibility sizes.
struct PlannerDayBlock: View {
    let day: MealPlanDay
    let date: Date
    let recipes: [String: Recipe]
    let kcal: Int?
    let match: (Recipe) -> RecipeMatch
    let isUnsafe: (Recipe) -> Bool
    let onSwap: (MealPlanSlotKey) -> Void
    let onToggleLock: (MealPlanSlotKey) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// v3: one card per day; the day number sits in a tomato disc beside the date.
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AdaptiveStack(verticalAlignment: .center, spacing: Space.s3) {
                numeral
                header
            }
            .padding(.bottom, Space.s2)
            content
        }
        .padding(.horizontal, Space.s4)
        .padding(.top, Space.s4)
        .padding(.bottom, Space.s1)
        .cardSurface()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("planner_day_\(day.index)")
    }

    private static let numeralDisc: CGFloat = 40

    private var numeral: some View {
        Text(verbatim: "\(day.index + 1)")
            .typeStyle(.numeralM)
            .foregroundStyle(Color.accent)
            .frame(width: Self.numeralDisc, height: Self.numeralDisc)
            .background(Circle().fill(Color.accent.opacity(0.12)))
            .accessibilityHidden(true)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            if let note = day.note {
                Text(verbatim: note)
                    .typeStyle(.callout)
                    .foregroundStyle(Color.cobalt)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("planner_day_note_\(day.index)")
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(day.slots) { slot in
                    let recipe = slot.recipeId.flatMap { recipes[$0] }
                    PlannerSlotRow(
                        slot: slot,
                        recipe: recipe,
                        match: recipe.map(match),
                        isUnsafe: recipe.map(isUnsafe) ?? false,
                        showsRule: slot.id != day.slots.last?.id,
                        onSwap: { onSwap(slot.key) },
                        onToggleLock: { onToggleLock(slot.key) }
                    )
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Kicker(MastheadDate.kicker(for: date), color: .ink)
            Spacer(minLength: Space.s2)
            if let kcal {
                Text("≈ \(kcal) kcal")
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spokenHeader))
        .accessibilityAddTraits(.isHeader)
    }

    /// "1. gün, Salı · 8 Aralık, Günlük yaklaşık 1335 kilokalori, kişi başı"
    private var spokenHeader: String {
        var parts = [String(appLocalized: "\(day.index + 1). gün"), MastheadDate.kicker(for: date)]
        if let kcal {
            parts.append(String(appLocalized: "Günlük yaklaşık \(kcal) kilokalori, kişi başı"))
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Slot row

/// Meal row (planner.md ③): plate, meal kicker, title, "20 dk · Hazır" / "2 eksik", then the
/// lock and swap icon buttons (ink). Tap the row → recipe detail.
struct PlannerSlotRow: View {
    let slot: MealPlanSlot
    let recipe: Recipe?
    let match: RecipeMatch?
    let isUnsafe: Bool
    var showsRule: Bool = true
    let onSwap: () -> Void
    let onToggleLock: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: Space.s2) {
                if let recipe {
                    NavigationLink {
                        RecipeDetailView(recipe: recipe, source: "planner")
                    } label: {
                        content(recipe)
                    }
                    .buttonStyle(PressableRowStyle())
                    .accessibilityIdentifier("planner_slot_\(slot.id)")
                } else {
                    emptyContent
                }
                lockButton
                swapButton
            }
            .padding(.vertical, Space.s2)
            .frame(minHeight: Theme.minRowHeight)
            if showsRule {
                Rule(.hair)
            }
        }
        .motion(.state, value: recipe?.id)
        .sensoryFeedback(.selection, trigger: recipe?.id)
        .sensoryFeedback(.impact(weight: .light), trigger: slot.isLocked)
    }

    private var lockButton: some View {
        Button(action: onToggleLock) {
            Image(systemName: slot.isLocked ? "lock.fill" : "lock.open")
        }
        .buttonStyle(IconButtonStyle())
        .disabled(recipe == nil)
        .accessibilityLabel(slot.isLocked ? String(appLocalized: "Kilidi aç") : String(appLocalized: "Kilitle"))
        .accessibilityIdentifier("planner_lock_\(slot.id)")
    }

    private var swapButton: some View {
        Button(action: onSwap) {
            Image(systemName: "arrow.triangle.2.circlepath")
        }
        .buttonStyle(IconButtonStyle())
        .disabled(slot.isLocked)
        .accessibilityLabel(String(appLocalized: "Değiştir"))
        .accessibilityIdentifier("planner_swap_\(slot.id)")
    }

    private func content(_ recipe: Recipe) -> some View {
        HStack(alignment: .center, spacing: Space.s3) {
            PlateImage(recipe: recipe, size: .xs)
            VStack(alignment: .leading, spacing: 2) {
                Kicker(slot.key.time.displayName.localizedKey)
                Text(verbatim: recipe.displayTitle)
                    .typeStyle(.rowTitle)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                statusLine(recipe)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Tarifi açar")
    }

    @ViewBuilder
    private func statusLine(_ recipe: Recipe) -> some View {
        if isUnsafe {
            Text("Alerjen içerebilir, değiştir")
                .typeStyle(.meta)
                .foregroundStyle(Color.accent)
        } else {
            HStack(spacing: Space.s1) {
                Text("\(recipe.cookingTimeMinutes) dk")
                    .foregroundStyle(Color.inkSoft)
                if let match {
                    Text(verbatim: "·")
                        .foregroundStyle(Color.inkSoft)
                        .accessibilityHidden(true)
                    if match.missingCount == 0 {
                        Text("Hazır")
                            .foregroundStyle(Color.olive)
                    } else {
                        Text("\(match.missingCount) eksik")
                            .foregroundStyle(Color.accent)
                    }
                }
            }
            .typeStyle(.meta)
            .monospacedDigit()
        }
    }

    private var emptyContent: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            PlateImage(assetName: nil, title: "", size: .xs)
            VStack(alignment: .leading, spacing: 2) {
                Kicker(slot.key.time.displayName.localizedKey)
                Text("Uygun tarif kalmadı")
                    .typeStyle(.rowTitle)
                    .foregroundStyle(Color.inkSoft)
                Text("Daha az gün seçmeyi ya da tercihleri esnetmeyi dene.")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("planner_slot_\(slot.id)")
    }
}

// MARK: - Missing ingredients

/// "MENÜ İÇİN EKSİKLER · 12" and a plain comma-separated paragraph (planner.md ④).
struct PlannerMissingSection: View {
    let items: [MealPlanShoppingItem]

    static let previewCount = 8

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Menü için eksikler"), count: items.isEmpty ? nil : items.count)
            if items.isEmpty {
                Text("Bu menü için eksik yok, dolabın hazır!")
                    .typeStyle(.body)
                    .foregroundStyle(Color.olive)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("planner_shopping_none")
            } else {
                Text(verbatim: previewNames)
                    .typeStyle(.reading)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                if items.count > Self.previewCount {
                    Text("+\(items.count - Self.previewCount) malzeme daha")
                        .typeStyle(.meta)
                        .foregroundStyle(Color.inkSoft)
                }
            }
        }
    }

    private var previewNames: String {
        items.prefix(Self.previewCount).map(\.displayName).joined(separator: ", ")
    }
}

// MARK: - Home entry

/// "Haftalık menü" row for Home; wrap it in a `NavigationLink { MealPlannerView() }`.
struct MealPlannerEntryCard: View {
    @Environment(MealPlanStore.self) private var plans

    var body: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Haftalık menü")
                    .typeStyle(.rowTitle)
                    .foregroundStyle(Color.ink)
                Text(subtitle)
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Theme.rowPadding)
        .frame(minHeight: Theme.minRowHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        guard let plan = plans.plan, !plan.isEmpty else {
            return String(appLocalized: "Dolabına ve bütçene göre bir haftalık plan çıkaralım")
        }
        return String(appLocalized: "\(plan.days.count) günlük menün hazır · \(plan.recipeIds.count) öğün")
    }
}
