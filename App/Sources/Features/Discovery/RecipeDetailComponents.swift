import NeYesemCore
import SwiftUI

// MARK: - Servings

/// "− 4 kişilik +" with a reset back to the recipe's own servings.
struct RecipeServingsStepper: View {
    @Binding var servings: Int
    let originalServings: Int

    static let range = 1...12

    var body: some View {
        // At accessibility text sizes the − / + buttons drop below the label.
        AdaptiveStack(spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 36, height: 36)
                    .background(Color.olive, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(servings) kişilik")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Color.ink)
                        .contentTransition(.numericText(value: Double(servings)))
                        .accessibilityIdentifier("servings_value")
                    if servings != originalServings {
                        Button("Tarif \(originalServings) kişilik · sıfırla") {
                            servings = originalServings
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.tomato)
                        .accessibilityIdentifier("servings_reset")
                    } else {
                        Text("Miktarlar porsiyona göre ayarlanır")
                            .font(.caption)
                            .foregroundStyle(Color.inkSoft)
                    }
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 12) {
                stepButton(symbol: "minus", delta: -1, identifier: "servings_minus", label: String(localized: "Porsiyonu azalt"))
                stepButton(symbol: "plus", delta: 1, identifier: "servings_plus", label: String(localized: "Porsiyonu artır"))
            }
        }
        .padding(12)
        .background(Color.olive.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .sensoryFeedback(.selection, trigger: servings)
        .animation(.snappy, value: servings)
        .accessibilityElement(children: .contain)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(by: 1)
            case .decrement: change(by: -1)
            @unknown default: break
            }
        }
    }

    private func stepButton(symbol: String, delta: Int, identifier: String, label: String) -> some View {
        let target = servings + delta
        return Button {
            change(by: delta)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(Self.range.contains(target) ? Color.olive : Color.inkSoft.opacity(0.4))
                .frame(width: 44, height: 44)
                .background(Color.card, in: Circle())
                .overlay(Circle().strokeBorder(Color.olive.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(PressableCardStyle())
        .disabled(!Self.range.contains(target))
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    private func change(by delta: Int) {
        let target = servings + delta
        guard Self.range.contains(target) else { return }
        servings = target
    }
}

// MARK: - Nutrition

/// Per-serving nutrition: kcal prominently, then macros as small columns.
struct RecipeNutritionCard: View {
    let nutrition: Nutrition
    let servings: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(nutrition.kcal)")
                    .monospacedDigit()
                    .scaledFont(size: 34, weight: .heavy, design: .rounded, relativeTo: .largeTitle)
                    .foregroundStyle(Color.tomato)
                Text("kcal")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.tomato)
                Spacer(minLength: 0)
                Text("porsiyon başına")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.inkSoft)
            }
            AdaptiveStack(spacing: 8) {
                macro(String(localized: "Protein"), nutrition.protein, tint: .plum)
                macro(String(localized: "Karbonhidrat"), nutrition.carbs, tint: .saffron)
                macro(String(localized: "Yağ"), nutrition.fat, tint: .amber)
                macro(String(localized: "Lif"), nutrition.fiber, tint: .olive)
            }
            Text(footnote)
                .font(.caption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("nutrition_card")
    }

    private var footnote: String {
        let total = nutrition.kcal * max(servings, 1)
        return String(localized: "Yaklaşık değerler. \(servings) porsiyonun tamamı ≈ \(total) kcal.")
    }

    private func macro(_ title: String, _ grams: Double, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(TurkishNumber.grams(grams))
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Capsule().fill(tint).frame(width: 22, height: 3)
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(Color.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Substitutions

/// "Yerine: Sıvı yağ" under a missing ingredient; green when the swap is in the pantry.
struct SubstitutionHintButton: View {
    let target: SubstitutionTarget
    let action: () -> Void

    private var best: IngredientSubstitution? {
        target.substitutions.first { $0.isAvailable(in: target.pantry) } ?? target.substitutions.first
    }

    private var isAvailable: Bool { best?.isAvailable(in: target.pantry) ?? false }

    var body: some View {
        if let best {
            Button(action: action) {
                HStack(spacing: 6) {
                    Image(systemName: isAvailable ? "checkmark.circle.fill" : "arrow.triangle.2.circlepath")
                        .font(.system(size: 12, weight: .bold))
                    Text("Yerine: \(TextNormalizer.capitalizedTurkish(best.substitute))")
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .lineLimit(1)
                    if isAvailable {
                        Text("· dolabında var")
                            .font(.system(.caption, design: .rounded, weight: .medium))
                            .lineLimit(1)
                    }
                    if target.substitutions.count > 1 {
                        Text("+\(target.substitutions.count - 1)")
                            .font(.system(.caption2, design: .rounded, weight: .bold))
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                }
                .foregroundStyle(isAvailable ? Color.olive : Color.amber)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background((isAvailable ? Color.olive : Color.saffron).opacity(0.13), in: Capsule())
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityLabel("\(target.ingredient.displayName) yerine \(best.substitute) kullanabilirsin")
            .accessibilityHint("Tüm alternatifleri gösterir")
            .accessibilityIdentifier("substitution_hint")
        }
    }
}

/// Every known swap for one ingredient, with amount, availability and a tip.
struct SubstitutionsSheet: View {
    let target: SubstitutionTarget
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Dolabında \(target.ingredient.name) yoksa bunlardan birini kullanabilirsin.")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(target.substitutions, id: \.self) { substitution in
                        row(substitution)
                    }
                }
                .padding(20)
            }
            .readableContentWidth()
            .paperBackground()
            .navigationTitle("\(target.ingredient.displayName) yerine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam") { dismiss() }
                        .accessibilityIdentifier("substitutions_done")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ substitution: IngredientSubstitution) -> some View {
        let available = substitution.isAvailable(in: target.pantry)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(TextNormalizer.capitalizedTurkish(substitution.substitute))
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .foregroundStyle(Color.ink)
                Spacer(minLength: 0)
                Label(available ? "Dolabında var" : "Dolabında yok",
                      systemImage: available ? "checkmark.circle.fill" : "cart")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(available ? Color.olive : Color.inkSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background((available ? Color.olive : Color.inkSoft).opacity(0.12), in: Capsule())
            }
            Label(substitution.usageText(for: target.ingredient), systemImage: "scalemass.fill")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.saffron.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(substitution.note)
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}
