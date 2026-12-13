import NeYesemCore
import SwiftUI

// MARK: - Servings

/// `[ − | 4 | + ] kişi` (SYSTEM.md §5.10) bound to the detail's servings. The "Tarif 2 kişilik ·
/// sıfırla" link lives in the detail under the ingredients header.
struct RecipeServingsStepper: View {
    @Binding var servings: Int
    let originalServings: Int

    static let range = 1...12

    var body: some View {
        QuantityStepper(
            value: $servings,
            in: Self.range,
            unit: String(appLocalized: "kişi"),
            label: String(appLocalized: "Porsiyon")
        )
        .accessibilityIdentifier("servings_value")
    }
}

// MARK: - Nutrition

/// Per-serving nutrition as a typographic table (recipe-detail.md ⑩): Archivo numerals over
/// `meta` labels, hairline above, no card, no rings. Wraps to two columns at accessibility sizes.
struct RecipeNutritionCard: View {
    let nutrition: Nutrition
    let servings: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 5
        return Array(repeating: GridItem(.flexible(), spacing: Space.s3, alignment: .leading), count: count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "porsiyon başına"))
            LazyVGrid(columns: columns, alignment: .leading, spacing: Space.s4) {
                figure("\(nutrition.kcal)", String(appLocalized: "kcal"))
                figure(TurkishNumber.grams(nutrition.protein), String(appLocalized: "Protein"))
                figure(TurkishNumber.grams(nutrition.carbs), String(appLocalized: "Karbonhidrat"))
                figure(TurkishNumber.grams(nutrition.fat), String(appLocalized: "Yağ"))
                figure(TurkishNumber.grams(nutrition.fiber), String(appLocalized: "Lif"))
            }
            Text(footnote)
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("nutrition_card")
    }

    private var footnote: String {
        let total = nutrition.kcal * max(servings, 1)
        return String(appLocalized: "Yaklaşık değerler. \(servings) porsiyonun tamamı ≈ \(total) kcal.")
    }

    private func figure(_ value: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text(verbatim: value)
                .typeStyle(.numeralM)
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(verbatim: title)
                .typeStyle(.caption)
                .foregroundStyle(Color.inkSoft)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Substitutions

/// "Yerine: Patates · dolabında var ›" under a missing ingredient, as a cobalt text link.
struct SubstitutionHintButton: View {
    let target: SubstitutionTarget
    let action: () -> Void

    private var best: IngredientSubstitution? {
        target.substitutions.first { $0.isAvailable(in: target.pantry) } ?? target.substitutions.first
    }

    private var isAvailable: Bool { best?.isAvailable(in: target.pantry) ?? false }

    var body: some View {
        if let best {
            let substitute: String = IngredientNames.display(best.substitute)
            Button(action: action) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                    Text("Yerine: \(substitute)")
                    if isAvailable {
                        Text("· dolabında var")
                    }
                    if target.substitutions.count > 1 {
                        Text(verbatim: "+\(target.substitutions.count - 1)")
                    }
                    Image(systemName: "chevron.right")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                }
                .typeStyle(.meta)
                .foregroundStyle(Color.cobalt)
                .lineLimit(1)
                .frame(minHeight: Theme.minHit, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityLabel("\(target.ingredient.localizedName) yerine \(best.displaySubstitute) kullanabilirsin")
            .accessibilityHint("Tüm alternatifleri gösterir")
            .accessibilityIdentifier("substitution_hint")
        }
    }
}

/// Every known swap for one ingredient, with amount, availability and a tip, as ruled rows.
struct SubstitutionsSheet: View {
    let target: SubstitutionTarget
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Dolabında \(target.ingredient.name) yoksa bunlardan birini kullanabilirsin.")
                        .typeStyle(.reading)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, Space.s4)
                    ForEach(target.substitutions, id: \.self) { substitution in
                        Rule(.hair)
                        row(substitution)
                    }
                }
                .screenMargin()
                .padding(.vertical, Space.s4)
            }
            .readableContentWidth()
            .scrollContentBackground(.hidden)
            .background(Color.raised.ignoresSafeArea())
            .navigationTitle("\(target.ingredient.localizedName) yerine")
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
        .presentationBackground(Color.raised)
    }

    private func row(_ substitution: IngredientSubstitution) -> some View {
        let available = substitution.isAvailable(in: target.pantry)
        return VStack(alignment: .leading, spacing: Space.s2) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                Text(verbatim: IngredientNames.display(substitution.substitute))
                    .typeStyle(.rowTitle)
                    .foregroundStyle(Color.ink)
                Spacer(minLength: 0)
                Text(available ? "Dolabında var" : "Dolabında yok")
                    .typeStyle(.meta)
                    .foregroundStyle(available ? Color.olive : Color.inkSoft)
            }
            Text(verbatim: substitution.usageText(for: target.ingredient))
                .typeStyle(.callout)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: substitution.displayNote)
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Space.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
