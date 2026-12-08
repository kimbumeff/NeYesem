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
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.horizontal, 8)
                        .contentTransition(.numericText(countsDown: true))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isFinished
            ? String(localized: "Süre doldu")
            : String(localized: "\(remaining / 60) dakika \(Int(remaining % 60)) saniye"))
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

    private var ingredientNames: String { ingredients.map(\.displayName).joined(separator: ", ") }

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
        .accessibilityLabel(String(localized: "Bu adımda: \(ingredientNames)"))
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
            .readableContentWidth()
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

/// Ring timer for one step with start / pause / reset.
struct StepTimerCard: View {
    let total: Int
    let remaining: Int
    let isRunning: Bool
    let isFinished: Bool
    /// Paused part-way or finished: "Sıfırla" is offered.
    let canReset: Bool
    let onToggle: () -> Void
    let onReset: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var status: String {
        if isFinished { return String(localized: "Süre doldu!") }
        if isRunning { return String(localized: "Pişiyor…") }
        return canReset ? String(localized: "Duraklatıldı") : String(localized: "Zamanlayıcı")
    }

    var body: some View {
        // Ring above the controls at accessibility text sizes.
        AdaptiveStack(spacing: 18) {
            TimerRing(total: total, remaining: remaining, isFinished: isFinished)
                .frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 10) {
                Text(status)
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(isFinished ? Color.tomato : Color.ink)
                HStack(spacing: 8) {
                    Button(action: onToggle) {
                        Label(
                            isRunning ? String(localized: "Durdur")
                                : (isFinished ? String(localized: "Yeniden") : String(localized: "Başlat")),
                            systemImage: isRunning ? "pause.fill" : "play.fill"
                        )
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(isRunning ? Color.ink : Color.white)
                        .contentTransition(.symbolEffect(.replace))
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .background {
                            if isRunning {
                                Capsule().fill(Color.well)
                            } else {
                                Capsule().fill(Theme.tomatoGradient)
                            }
                        }
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityIdentifier("cooking_timer_toggle")

                    if canReset {
                        Button(action: onReset) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(.subheadline, weight: .bold))
                                .foregroundStyle(Color.ink)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Color.well))
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityLabel("Sıfırla")
                        .accessibilityIdentifier("cooking_timer_reset")
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .cardSurface()
    }
}

/// Every timer of this cooking session, visible on any step. Tapping one jumps to its step.
struct RunningTimersStrip: View {
    let timers: [CookingTimer]
    let now: Date
    let currentStep: Int
    let onSelect: (Int) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(timers) { timer in
                    Button {
                        onSelect(timer.id)
                    } label: {
                        chip(timer)
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityIdentifier("cooking_timer_chip_\(timer.id + 1)")
                }
            }
            // Room for the chips' 44pt touch area inside the scroll view; layout is unchanged.
            .padding(.vertical, 6)
        }
        .padding(.vertical, -6)
    }

    private func chip(_ timer: CookingTimer) -> some View {
        let left: Int = timer.remaining(at: now)
        let tint: Color = timer.isFinished ? .tomato : (timer.isRunning ? .olive : .inkSoft)
        return HStack(spacing: 6) {
            Image(systemName: timer.isFinished ? "bell.fill" : (timer.isRunning ? "timer" : "pause.fill"))
                .font(.caption.weight(.bold))
                .foregroundStyle(tint)
            Text(timer.title)
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.ink)
            Text(timer.isFinished ? String(localized: "Bitti") : Self.clock(left))
                .font(.system(.caption, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 32)
        .background(Color.card, in: Capsule())
        .overlay(Capsule().strokeBorder(timer.id == currentStep ? tint : Color.rule, lineWidth: timer.id == currentStep ? 1.5 : 0.5))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(timer.title), " + (timer.isFinished
            ? String(localized: "süre doldu")
            : String(localized: "\(left / 60) dakika \(Int(left % 60)) saniye")))
        .accessibilityHint("Adıma git")
        .expandedHitArea(6, edges: .vertical)
    }

    static func clock(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let rest = seconds % 60
        return "\(minutes):" + (rest < 10 ? "0\(rest)" : "\(rest)")
    }
}
