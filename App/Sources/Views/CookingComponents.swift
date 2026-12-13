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

/// Marks quantities and durations inside a step's text ("**8 dakika**", "2 su bardağı") so they
/// can be drawn in `accent` (SYSTEM.md §5.12). Plain text otherwise; never invents numbers.
enum StepTextHighlighter {
    private static let units = [
        "su bardağı", "çay bardağı", "yemek kaşığı", "tatlı kaşığı", "çay kaşığı", "kahve fincanı",
        "dakika", "saniye", "saat", "dk", "sn", "derece", "gram", "gr", "kg", "ml", "litre", "lt",
        "adet", "diş", "tutam", "demet", "paket", "dilim",
        // English step text
        "cups", "cup", "tbsp", "tsp", "tablespoons", "tablespoon", "teaspoons", "teaspoon",
        "minutes", "minute", "min", "seconds", "second", "hours", "hour", "grams", "g",
        "cloves", "clove", "pinch", "slices", "slice", "pieces", "piece"
    ]

    private static let expression: NSRegularExpression? = {
        let unitPattern = StepTextHighlighter.units
            .map { NSRegularExpression.escapedPattern(for: $0) }
            .joined(separator: "|")
        let pattern = "\\d+(?:[.,]\\d+)?(?:\\s*[-–]\\s*\\d+(?:[.,]\\d+)?)?(?:\\s*°C?)?(?:\\s*(?:\(unitPattern))(?![\\p{L}]))?"
        return try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }()

    /// The text with every number (+ unit) run coloured `color`.
    static func attributed(_ text: String, color: Color) -> AttributedString {
        var result = AttributedString(text)
        guard let regex = Self.expression else { return result }
        let whole = NSRange(text.startIndex..<text.endIndex, in: text)
        for match in regex.matches(in: text, options: [], range: whole) {
            guard let range: Range<AttributedString.Index> = Range(match.range, in: result) else { continue }
            result[range].foregroundColor = color
        }
        return result
    }
}

/// ① Progress as a row of 2pt segments: done/current `ink`, the rest `rule` (SYSTEM.md §5.12).
struct CookingStepProgress: View {
    let current: Int
    let total: Int

    static let barHeight: CGFloat = 4

    var body: some View {
        HStack(spacing: Space.s1) {
            ForEach(0..<max(total, 1), id: \.self) { step in
                Capsule()
                    .fill(step <= current ? Color.accent : Color.rule)
                    .frame(height: CookingStepProgress.barHeight)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}

/// ③ Step position as one Text so VoiceOver and UI tests read a single static text "Adım 3 / 7".
struct CookingStepNumber: View {
    let number: Int
    let total: Int

    init(number: Int, total: Int) {
        self.number = number
        self.total = total
    }

    /// v3: a tomato kicker "ADIM 2 / 7" above the instruction instead of a giant numeral.
    var body: some View {
        Text(verbatim: AppLocale.uppercased(String(appLocalized: "Adım \(number) / \(total)")))
            .typeStyle(.kicker)
            .foregroundStyle(Color.accent)
            .monospacedDigit()
            .lineLimit(1)
            .contentTransition(.numericText())
            .accessibilityLabel(Text("Adım \(number) / \(total)"))
    }
}

/// ④ "BU ADIMDA": the ingredients this step uses, each on a small plate with its amount.
/// Horizontal; a vertical list at accessibility sizes.
struct StepIngredientStrip: View {
    let ingredients: [RecipeIngredient]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var ingredientNames: String { ingredients.map(\.displayName).joined(separator: ", ") }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Space.s2) { items }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Space.s4) { items }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(appLocalized: "Bu adımda: \(ingredientNames)"))
    }

    private var items: some View {
        ForEach(Array(ingredients.enumerated()), id: \.offset) { _, ingredient in
            HStack(spacing: Space.s2) {
                PlateImage(ingredient: TextNormalizer.normalizeIngredient(ingredient.name), size: .xs)
                Text(verbatim: label(for: ingredient))
                    .typeStyle(.callout)
                    .foregroundStyle(Color.ink)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            }
            .padding(.leading, Space.s1)
            .padding(.trailing, Space.s4)
            .padding(.vertical, Space.s1)
            .background(Color.raised, in: Capsule())
        }
    }

    private func label(for ingredient: RecipeIngredient) -> String {
        guard let amount = ingredient.amountText else { return ingredient.localizedName }
        return "\(amount) \(ingredient.localizedName.lowercased(with: AppLocale.locale))"
    }
}

/// Full ingredient list as a sheet during cooking: plate, name, amount; hairline rows.
struct CookingIngredientsSheet: View {
    let recipe: Recipe
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { _, ingredient in
                        row(ingredient)
                        Rule(.hair)
                    }
                }
                .screenMargin()
            }
            .readableContentWidth()
            .scrollContentBackground(.hidden)
            .background(Color.raised.ignoresSafeArea())
            .navigationTitle("Malzemeler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Bitti") { dismiss() }
                }
            }
        }
        .presentationBackground(Color.raised)
    }

    private func row(_ ingredient: RecipeIngredient) -> some View {
        HStack(spacing: Space.s3) {
            PlateImage(ingredient: TextNormalizer.normalizeIngredient(ingredient.name), size: .xs)
            Text(verbatim: ingredient.localizedName)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
            Spacer(minLength: Space.s2)
            if let amount = ingredient.amountText {
                Text(verbatim: amount)
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.vertical, Theme.rowPadding)
        .frame(minHeight: Theme.minRowHeight)
        .accessibilityElement(children: .combine)
    }
}

/// ② Timers of other steps (SYSTEM.md §5.11): one line each — step label `meta` + `numeralM` time
/// in `cobalt` (`accent` "Bitti" when done) — separated by hairlines. Tapping one jumps to its step.
struct RunningTimersStrip: View {
    let timers: [CookingTimer]
    let now: Date
    let currentStep: Int
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(timers) { timer in
                Button {
                    onSelect(timer.id)
                } label: {
                    line(timer)
                }
                .buttonStyle(PressableRowStyle())
                .accessibilityIdentifier("cooking_timer_chip_\(timer.id + 1)")
                Rule(.hair)
            }
        }
    }

    private func line(_ timer: CookingTimer) -> some View {
        let left: Int = timer.remaining(at: now)
        let tone: Color = timer.isFinished ? .accent : (timer.isRunning ? .cobalt : .inkSoft)
        return HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Text(verbatim: timer.title)
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
            Spacer(minLength: Space.s2)
            Text(verbatim: timer.isFinished ? String(appLocalized: "Bitti") : Self.clock(left))
                .typeStyle(.numeralM)
                .foregroundStyle(tone)
        }
        .frame(minHeight: Theme.minHit)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(timer.title), " + (timer.isFinished
            ? String(appLocalized: "süre doldu")
            : String(appLocalized: "\(left / 60) dakika \(Int(left % 60)) saniye")))
        .accessibilityHint("Adıma git")
        .accessibilityAddTraits(.updatesFrequently)
    }

    static func clock(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let rest = seconds % 60
        return "\(minutes):" + (rest < 10 ? "0\(rest)" : "\(rest)")
    }
}
