import NeYesemCore
import SwiftUI

// Building blocks of `MealPlannerView`: setup card, day cards, slot rows, shopping card and the
// Home entry card.

extension MealPlanTime {
    var symbolName: String {
        switch self {
        case .kahvalti: return "sun.horizon.fill"
        case .ogle: return "sun.max.fill"
        case .aksam: return "moon.stars.fill"
        }
    }

    var tint: Color {
        switch self {
        case .kahvalti: return .saffron
        case .ogle: return .olive
        case .aksam: return .plum
        }
    }
}

// MARK: - Setup

struct PlannerSetupCard: View {
    @Binding var options: MealPlanOptions
    let hasPlan: Bool
    let onGenerate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Menünü ayarla")
                .font(.display(19))
                .foregroundStyle(Color.ink)
            stepperRow(
                title: String(localized: "Kaç gün?"), value: String(localized: "\(options.days) gün"), symbol: "calendar",
                binding: Binding(get: { options.days }, set: { options = options.with(days: $0) }),
                range: MealPlanOptions.dayRange, identifier: "planner_days"
            )
            mealPicker
            stepperRow(
                title: String(localized: "Kaç kişilik?"), value: String(localized: "\(Int(options.servings)) kişi"), symbol: "person.2.fill",
                binding: Binding(get: { options.servings }, set: { options = options.with(servings: $0) }),
                range: MealPlanOptions.servingsRange, identifier: "planner_servings"
            )
            Divider().overlay(Color.rule)
            toggleRow(String(localized: "Bütçe dostu"), detail: String(localized: "Ekonomik tarifler öne çıksın"), symbol: "turkishlirasign.circle.fill",
                      tint: .olive, isOn: Binding(get: { options.budgetFriendly },
                                                  set: { options = options.with(budgetFriendly: $0) }),
                      identifier: "planner_budget")
            toggleRow(String(localized: "Hafif"), detail: String(localized: "Daha az kalorili, hafif tabaklar"), symbol: "leaf.fill",
                      tint: .olive, isOn: Binding(get: { options.light }, set: { options = options.with(light: $0) }),
                      identifier: "planner_light")
            toggleRow(String(localized: "Dolaptakileri öncele"), detail: String(localized: "Daha az eksik, daha kısa alışveriş"), symbol: "refrigerator.fill",
                      tint: .tomato, isOn: Binding(get: { options.preferPantry },
                                                   set: { options = options.with(preferPantry: $0) }),
                      identifier: "planner_pantry")
            Button(action: onGenerate) {
                Label(hasPlan ? "Tümünü yeniden oluştur" : "Menüyü oluştur",
                      systemImage: hasPlan ? "arrow.clockwise" : "wand.and.stars")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(options.mealTimes.isEmpty)
            .accessibilityIdentifier("planner_generate")
        }
        .padding(18)
        .cardSurface()
    }

    private var mealPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Hangi öğünler?")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.inkSoft)
            HStack(spacing: 8) {
                ForEach(MealPlanTime.allCases, id: \.self) { time in
                    let isOn = options.mealTimes.contains(time)
                    // The last selected meal cannot be switched off.
                    let isLastOne = isOn && options.mealTimes.count == 1
                    Button {
                        options = options.toggling(time)
                    } label: {
                        mealChip(time, isOn: isOn)
                    }
                    .buttonStyle(PressableCardStyle())
                    .disabled(isLastOne)
                    .accessibilityLabel(time.displayName.localizedKey)
                    .accessibilityValue(isOn ? "Seçili" : "Seçili değil")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .accessibilityIdentifier("planner_meal_\(time.rawValue)")
                }
            }
        }
    }

    private func mealChip(_ time: MealPlanTime, isOn: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: time.symbolName)
                .font(.system(size: 12, weight: .bold))
                .accessibilityHidden(true)
            Text(time.displayName.localizedKey)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(isOn && time != .kahvalti ? Color.white : Color.ink)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 40)
        .background(Capsule().fill(isOn ? time.tint : time.tint.opacity(0.13)))
        .overlay(Capsule().strokeBorder(time.tint.opacity(isOn ? 0 : 0.3), lineWidth: 1))
        .contentShape(Capsule())
    }

    private func stepperRow(
        title: String, value: String, symbol: String, binding: Binding<Int>,
        range: ClosedRange<Int>, identifier: String
    ) -> some View {
        Stepper(value: binding, in: range) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.tomato)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(.body, design: .rounded, weight: .medium))
                    .foregroundStyle(Color.ink)
                Spacer(minLength: 4)
                Text(value)
                    .font(.rounded(.body, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.ink)
            }
        }
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityIdentifier(identifier)
    }

    private func toggleRow(
        _ title: String, detail: String, symbol: String, tint: Color,
        isOn: Binding<Bool>, identifier: String
    ) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(.body, design: .rounded, weight: .medium))
                        .foregroundStyle(Color.ink)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
            }
        }
        .tint(tint)
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - Day card

struct PlannerDayCard: View {
    let day: MealPlanDay
    let date: Date
    let recipes: [String: Recipe]
    let kcal: Int?
    let match: (Recipe) -> RecipeMatch
    let isUnsafe: (Recipe) -> Bool
    let onSwap: (MealPlanSlotKey) -> Void
    let onToggleLock: (MealPlanSlotKey) -> Void

    /// Dates follow the app language (`tr_TR` when Turkish, as before).
    private static var dateLocale: Locale {
        let language = Bundle.main.preferredLocalizations.first ?? "tr"
        return Locale(identifier: language == "tr" ? "tr_TR" : language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if let note = day.note {
                Label(note, systemImage: "sparkles")
                    .font(.system(.footnote, design: .rounded, weight: .medium))
                    .foregroundStyle(Color.plum)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.plum.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityIdentifier("planner_day_note_\(day.index)")
            }
            ForEach(day.slots) { slot in
                let recipe = slot.recipeId.flatMap { recipes[$0] }
                PlannerSlotRow(
                    slot: slot,
                    recipe: recipe,
                    match: recipe.map(match),
                    isUnsafe: recipe.map(isUnsafe) ?? false,
                    onSwap: { onSwap(slot.key) },
                    onToggleLock: { onToggleLock(slot.key) }
                )
                if slot.id != day.slots.last?.id {
                    Divider().overlay(Color.rule)
                }
            }
        }
        .padding(16)
        .cardSurface()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("planner_day_\(day.index)")
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(day.index + 1). GÜN")
                    .font(.eyebrow)
                    .tracking(1)
                    .foregroundStyle(Color.tomato)
                Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Self.dateLocale)))
                    .font(.display(21))
                    .foregroundStyle(Color.ink)
            }
            Spacer()
            if let kcal {
                MetaPill(symbol: "bolt.heart.fill", text: String(localized: "≈ \(kcal) kcal"), tint: .tomato)
                    .accessibilityLabel("Günlük yaklaşık \(kcal) kilokalori, kişi başı")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Slot row

struct PlannerSlotRow: View {
    let slot: MealPlanSlot
    let recipe: Recipe?
    let match: RecipeMatch?
    let isUnsafe: Bool
    let onSwap: () -> Void
    let onToggleLock: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            if let recipe {
                NavigationLink {
                    RecipeDetailView(recipe: recipe, source: "planner")
                } label: {
                    content(recipe)
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityIdentifier("planner_slot_\(slot.id)")
            } else {
                emptyContent
            }
            VStack(spacing: 6) {
                iconButton(
                    symbol: slot.isLocked ? "lock.fill" : "lock.open",
                    tint: slot.isLocked ? .olive : .inkSoft,
                    label: slot.isLocked ? String(localized: "Kilidi aç") : String(localized: "Kilitle"),
                    identifier: "planner_lock_\(slot.id)",
                    action: onToggleLock
                )
                .disabled(recipe == nil)
                iconButton(
                    symbol: "arrow.triangle.2.circlepath",
                    tint: .tomato,
                    label: String(localized: "Değiştir"),
                    identifier: "planner_swap_\(slot.id)",
                    action: onSwap
                )
                .disabled(slot.isLocked)
            }
        }
    }

    private func content(_ recipe: Recipe) -> some View {
        HStack(spacing: 12) {
            RecipeArtwork(recipe: recipe, cornerRadius: 14, emojiSize: 28)
                .frame(width: 66, height: 66)
                .overlay(alignment: .topLeading) {
                    if slot.isLocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color.white)
                            .padding(5)
                            .background(Color.olive, in: Circle())
                            .offset(x: -4, y: -4)
                    }
                }
            VStack(alignment: .leading, spacing: 4) {
                mealLabel
                Text(recipe.title)
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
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
            Label("Alerjen içerebilir, değiştir", systemImage: "exclamationmark.triangle.fill")
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.tomato)
        } else {
            HStack(spacing: 6) {
                MetaPill(symbol: "clock.fill", text: String(localized: "\(recipe.cookingTimeMinutes) dk"), tint: .saffron)
                if let match {
                    if match.missingCount == 0 {
                        MetaPill(symbol: "checkmark.circle.fill", text: String(localized: "Hazır"), tint: .olive)
                    } else {
                        MetaPill(symbol: "cart.fill", text: String(localized: "\(match.missingCount) eksik"), tint: .tomato)
                    }
                }
            }
        }
    }

    private var mealLabel: some View {
        Label(slot.key.time.displayName.localizedKey, systemImage: slot.key.time.symbolName)
            .font(.system(.caption, design: .rounded, weight: .bold))
            .foregroundStyle(slot.key.time.tint)
            .labelStyle(.titleAndIcon)
    }

    private var emptyContent: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.well)
                .frame(width: 66, height: 66)
                .overlay {
                    Image(systemName: "questionmark")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Color.inkSoft)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                mealLabel
                Text("Uygun tarif kalmadı")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.inkSoft)
                Text("Daha az gün seçmeyi ya da tercihleri esnetmeyi dene.")
                    .font(.caption)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("planner_slot_\(slot.id)")
    }

    private func iconButton(
        symbol: String, tint: Color, label: String, identifier: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(tint.opacity(0.12), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - Shopping

struct PlannerShoppingCard: View {
    let items: [MealPlanShoppingItem]
    let onAdd: () -> Void

    static let previewCount = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(
                title: String(localized: "Menü için eksikler"),
                trailing: items.isEmpty ? nil : String(localized: "\(items.count) malzeme"),
                symbol: "cart.fill"
            )
            if items.isEmpty {
                Label("Bu menü için eksik yok, dolabın hazır!", systemImage: "checkmark.seal.fill")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.olive)
                    .accessibilityIdentifier("planner_shopping_none")
            } else {
                VStack(spacing: 8) {
                    ForEach(items.prefix(Self.previewCount)) { item in
                        HStack(spacing: 10) {
                            IngredientThumbnail(
                                normalizedName: item.name,
                                category: CategoryGuesser.guess(item.name),
                                size: 32
                            )
                            Text(item.displayName)
                                .font(.system(.subheadline, design: .rounded, weight: .medium))
                                .foregroundStyle(Color.ink)
                            Spacer(minLength: 4)
                            if let amount = item.amountText {
                                Text(amount)
                                    .font(.system(.caption, design: .rounded, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.inkSoft)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if items.count > Self.previewCount {
                        Text("+\(items.count - Self.previewCount) malzeme daha")
                            .font(.caption)
                            .foregroundStyle(Color.inkSoft)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Button(action: onAdd) {
                    Label("Eksikleri alışveriş listesine ekle", systemImage: "cart.badge.plus")
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("planner_add_shopping")
            }
        }
        .padding(18)
        .cardSurface()
    }
}

// MARK: - Home entry

/// "Haftalık menü" card for Home; wrap it in a `NavigationLink { MealPlannerView() }`.
struct MealPlannerEntryCard: View {
    @Environment(MealPlanStore.self) private var plans

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 48, height: 48)
                .background(Theme.sunriseGradient, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Haftalık menü")
                    .font(.display(19))
                    .foregroundStyle(Color.ink)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.inkSoft.opacity(0.6))
                .accessibilityHidden(true)
        }
        .padding(14)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        guard let plan = plans.plan, !plan.isEmpty else {
            return String(localized: "Dolabına ve bütçene göre bir haftalık plan çıkaralım")
        }
        return String(localized: "\(plan.days.count) günlük menün hazır · \(plan.recipeIds.count) öğün")
    }
}
