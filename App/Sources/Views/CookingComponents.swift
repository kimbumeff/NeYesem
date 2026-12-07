import NeYesemCore
import SwiftUI

/// Finds the ingredients a step mentions ("Biberleri doğra" → Sivri biber) by word prefix,
/// tolerant of Turkish suffixes and final-consonant softening (kabak → kabağı).
enum StepIngredientMatcher {
    private static let turkish = Locale(identifier: "tr_TR")

    static func ingredients(for step: RecipeStep, in recipe: Recipe) -> [RecipeIngredient] {
        let text = step.instruction.lowercased(with: turkish)
        let words = text.split { !$0.isLetter }.map(String.init)
        return recipe.ingredients.filter { ingredient in
            let name = ingredient.name.lowercased(with: turkish)
            if text.contains(name), name.count >= 3 { return true }
            let parts = name.split { !$0.isLetter }.map(String.init)
            return parts.contains { part in
                let stem = Self.stem(part)
                guard stem.count >= 2 else { return false }
                return words.contains { $0.hasPrefix(stem) }
            }
        }
    }

    private static func stem(_ word: String) -> String {
        word.count >= 5 ? String(word.dropLast()) : word
    }
}

/// Circular countdown: saffron → tomato ring that empties as time runs out.
struct TimerRing: View {
    let total: Int
    let remaining: Int
    let isFinished: Bool
    var lineWidth: CGFloat = 12

    private var progress: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(remaining) / CGFloat(total)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.well, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: isFinished ? 1 : progress)
                .stroke(
                    AngularGradient(colors: [Color.saffron, Color.tomato, Color.saffron], center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: remaining)
            VStack(spacing: 0) {
                if isFinished {
                    Image(systemName: "bell.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color.tomato)
                        .symbolEffect(.pulse)
                } else {
                    Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Color.ink)
                        .contentTransition(.numericText(countsDown: true))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isFinished ? "Süre doldu" : "\(remaining / 60) dakika \(remaining % 60) saniye")
    }
}

/// Animated single-bar progress with a warm gradient fill.
struct CookingProgressBar: View {
    let current: Int
    let total: Int

    private var fraction: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(current + 1) / CGFloat(total)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.well)
                Capsule()
                    .fill(Theme.sunriseGradient)
                    .frame(width: max(8, proxy.size.width * fraction))
            }
        }
        .frame(height: 8)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: current)
        .accessibilityElement()
        .accessibilityLabel("Adım \(current + 1) / \(total)")
    }
}

/// Thumbnails of the ingredients this step uses.
struct StepIngredientStrip: View {
    let ingredients: [RecipeIngredient]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(ingredients.enumerated()), id: \.offset) { _, ingredient in
                    HStack(spacing: 8) {
                        IngredientThumbnail(
                            normalizedName: ingredient.name,
                            category: CategoryGuesser.guess(ingredient.name),
                            size: 30
                        )
                        VStack(alignment: .leading, spacing: 0) {
                            Text(ingredient.displayName)
                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                .foregroundStyle(Color.ink)
                            if let amount = ingredient.amountText {
                                Text(amount)
                                    .font(.caption2)
                                    .foregroundStyle(Color.inkSoft)
                            }
                        }
                    }
                    .padding(.leading, 6)
                    .padding(.trailing, 12)
                    .padding(.vertical, 6)
                    .background(Color.card, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.rule, lineWidth: 0.5))
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Bu adımda: " + ingredients.map(\.displayName).joined(separator: ", "))
    }
}

/// Full ingredient list as a sheet during cooking.
struct CookingIngredientsSheet: View {
    let recipe: Recipe
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { _, ingredient in
                    HStack(spacing: 12) {
                        IngredientThumbnail(
                            normalizedName: ingredient.name,
                            category: CategoryGuesser.guess(ingredient.name),
                            size: 38
                        )
                        Text(ingredient.displayName)
                            .foregroundStyle(Color.ink)
                        Spacer()
                        if let amount = ingredient.amountText {
                            Text(amount)
                                .font(.subheadline)
                                .monospacedDigit()
                                .foregroundStyle(Color.inkSoft)
                        }
                    }
                    .listRowBackground(Color.card)
                    .accessibilityElement(children: .combine)
                }
            }
            .paperBackground()
            .navigationTitle("Malzemeler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Bitti") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.tomato)
                }
            }
        }
    }
}
