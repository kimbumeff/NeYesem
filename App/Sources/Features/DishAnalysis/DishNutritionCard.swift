import NeYesemCore
import SwiftUI

/// The analysis result, typeset without a card: dish name, portion and confidence, the calorie
/// numeral, macro rows with hairline bars against everyday reference amounts, tips and the
/// "estimate" disclaimer. (Name kept from v1 for its call site.)
struct DishNutritionCard: View {
    let analysis: DishAnalysis

    /// Rough everyday reference amounts (grams) used only to size the bars.
    private static let references: (protein: Double, carbs: Double, fat: Double, fiber: Double) = (50, 260, 70, 25)

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s5) {
            Rule(.heavy)
            header
            calories
            macros
            if !analysis.tips.isEmpty { tips }
            disclaimer
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(verbatim: analysis.dishName)
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("dish_name")
            HStack(spacing: Space.s1) {
                Text(verbatim: analysis.portion)
                    .foregroundStyle(Color.inkSoft)
                Text(verbatim: "·")
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityHidden(true)
                Text(analysis.confidenceLevel.displayName.localizedKey)
                    .foregroundStyle(confidenceColor)
                    .accessibilityLabel("\(analysis.confidenceLevel.displayName.localizedKey), yüzde \(Int((analysis.confidence * 100).rounded()))")
            }
            .typeStyle(.meta)
        }
    }

    /// Confidence word colour; the word itself carries the meaning.
    private var confidenceColor: Color {
        switch analysis.confidenceLevel {
        case .high: return .olive
        case .medium: return .mustard
        case .low: return .accent
        }
    }

    private var calories: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Text(verbatim: "\(analysis.nutrition.kcal)")
                .typeStyle(.numeralXL)
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Kicker("kcal")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tahmini \(analysis.nutrition.kcal) kilokalori")
        .accessibilityIdentifier("dish_kcal")
    }

    private var macros: some View {
        VStack(alignment: .leading, spacing: 0) {
            MacroRow(title: String(appLocalized: "Protein"), grams: analysis.nutrition.protein, reference: Self.references.protein)
            MacroRow(title: String(appLocalized: "Karbonhidrat"), grams: analysis.nutrition.carbs, reference: Self.references.carbs)
            MacroRow(title: String(appLocalized: "Yağ"), grams: analysis.nutrition.fat, reference: Self.references.fat)
            MacroRow(title: String(appLocalized: "Lif"), grams: analysis.nutrition.fiber, reference: Self.references.fiber)
        }
    }

    private var tips: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            SectionHeader(String(appLocalized: "Küçük öneriler"), variant: .inline)
            ForEach(analysis.tips, id: \.self) { tip in
                HStack(alignment: .top, spacing: Space.s3) {
                    Rectangle()
                        .fill(Color.mustard)
                        .frame(width: Rule.heavyWidth)
                        .accessibilityHidden(true)
                    Text(verbatim: tip)
                        .typeStyle(.callout)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var disclaimer: some View {
        Text("Bunlar fotoğrafa dayalı tahmini değerlerdir; pişirme yağı ve porsiyon değiştikçe değişir. Tıbbi ya da diyet tavsiyesi değildir.")
            .typeStyle(.footnote)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("dish_disclaimer")
    }
}

/// "Protein ········ 15 g" with a 2pt ink bar against an everyday reference amount on a hairline.
private struct MacroRow: View {
    let title: String
    let grams: Double
    let reference: Double

    private var fraction: CGFloat {
        guard reference > 0 else { return 0 }
        return CGFloat(min(grams / reference, 1))
    }

    private var amountText: String {
        LocalizedQuantity.format(grams, .gram) ?? "0 g"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: title)
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                Spacer(minLength: Space.s2)
                Text(verbatim: amountText)
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.ink)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rule(.hair)
                    Rectangle()
                        .fill(Color.ink)
                        .frame(width: proxy.size.width * fraction, height: Rule.heavyWidth)
                }
            }
            .frame(height: Rule.heavyWidth)
            .accessibilityHidden(true)
        }
        .padding(.vertical, Space.s2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(title) \(amountText)"))
    }
}
