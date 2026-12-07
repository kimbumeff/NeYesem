import NeYesemCore
import SwiftUI

/// The analysis result: dish name, portion, confidence, a calorie ring split by macro energy,
/// macro bars against everyday reference amounts, tips and the "estimate" disclaimer.
struct DishNutritionCard: View {
    let analysis: DishAnalysis

    /// Rough everyday reference amounts (grams) used only to size the bars.
    private static let references: (protein: Double, carbs: Double, fat: Double, fiber: Double) = (50, 260, 70, 25)

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            HStack(alignment: .center, spacing: 18) {
                DishCalorieRing(analysis: analysis)
                    .frame(width: 128, height: 128)
                VStack(spacing: 10) {
                    MacroBar(title: String(localized: "Protein"), grams: analysis.nutrition.protein,
                             reference: Self.references.protein, color: .olive)
                    MacroBar(title: String(localized: "Karbonhidrat"), grams: analysis.nutrition.carbs,
                             reference: Self.references.carbs, color: .saffron)
                    MacroBar(title: String(localized: "Yağ"), grams: analysis.nutrition.fat,
                             reference: Self.references.fat, color: .tomato)
                    MacroBar(title: String(localized: "Lif"), grams: analysis.nutrition.fiber,
                             reference: Self.references.fiber, color: .plum)
                }
            }
            if !analysis.tips.isEmpty { tips }
            disclaimer
        }
        .padding(18)
        .cardSurface()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(analysis.dishName)
                .font(.display(26, weight: .bold))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("dish_name")
            HStack(spacing: 6) {
                MetaPill(symbol: "fork.knife", text: analysis.portion, tint: .saffron)
                MetaPill(symbol: confidenceSymbol, text: analysis.confidenceLevel.displayName.localizedKey, tint: confidenceTint)
                    .accessibilityLabel("\(analysis.confidenceLevel.displayName.localizedKey), yüzde \(Int((analysis.confidence * 100).rounded()))")
            }
        }
    }

    private var confidenceSymbol: String {
        switch analysis.confidenceLevel {
        case .high: return "checkmark.seal.fill"
        case .medium: return "questionmark.circle.fill"
        case .low: return "exclamationmark.circle.fill"
        }
    }

    private var confidenceTint: Color {
        switch analysis.confidenceLevel {
        case .high: return .olive
        case .medium: return .saffron
        case .low: return .tomato
        }
    }

    private var tips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Küçük öneriler", systemImage: "lightbulb.fill")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Color.saffron)
            ForEach(analysis.tips, id: \.self) { tip in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Circle().fill(Color.saffron).frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text(tip)
                        .font(.subheadline)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.saffron.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var disclaimer: some View {
        Label {
            Text("Bunlar fotoğrafa dayalı tahmini değerlerdir; pişirme yağı ve porsiyon değiştikçe değişir. Tıbbi ya da diyet tavsiyesi değildir.")
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "info.circle")
        }
        .font(.caption)
        .foregroundStyle(Color.inkSoft)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dish_disclaimer")
    }
}

/// Calories in the middle; the ring is split into protein / carbs / fat energy shares.
private struct DishCalorieRing: View {
    let analysis: DishAnalysis
    @State private var progress: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let lineWidth: CGFloat = 14
    private static let gap: CGFloat = 0.012

    var body: some View {
        let shares = analysis.macroEnergyShares
        let segments: [(Double, Double, Color)] = [
            (0, shares.protein, .olive),
            (shares.protein, shares.protein + shares.carbs, .saffron),
            (shares.protein + shares.carbs, 1, .tomato)
        ]
        ZStack {
            Circle()
                .stroke(Color.well, lineWidth: Self.lineWidth)
            if shares.protein + shares.carbs + shares.fat > 0 {
                ForEach(0..<segments.count, id: \.self) { index in
                    let segment = segments[index]
                    if segment.1 - segment.0 > Self.gap {
                        Circle()
                            .trim(from: CGFloat(segment.0) * progress,
                                  to: max(CGFloat(segment.0), CGFloat(segment.1) - Self.gap) * progress)
                            .stroke(segment.2, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                }
            }
            VStack(spacing: 0) {
                Text("\(analysis.nutrition.kcal)")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.ink)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("kcal")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.inkSoft)
            }
            .padding(.horizontal, Self.lineWidth + 4)
        }
        .padding(Self.lineWidth / 2)
        .onAppear {
            if reduceMotion {
                progress = 1
            } else {
                withAnimation(.easeOut(duration: 0.9)) { progress = 1 }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tahmini \(analysis.nutrition.kcal) kilokalori")
        .accessibilityIdentifier("dish_kcal")
    }
}

/// "Protein 15 g" with a bar filled relative to an everyday reference amount.
private struct MacroBar: View {
    let title: String
    let grams: Double
    let reference: Double
    let color: Color

    private var fraction: CGFloat {
        guard reference > 0 else { return 0 }
        return CGFloat(min(grams / reference, 1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.ink)
                Spacer(minLength: 4)
                Text("\(QuantityFormatter.format(grams, .gram) ?? "0 g")")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSoft)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.15))
                    Capsule().fill(color)
                        .frame(width: max(fraction > 0 ? 6 : 0, proxy.size.width * fraction))
                }
            }
            .frame(height: 7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(QuantityFormatter.format(grams, .gram) ?? "0 g")")
    }
}
