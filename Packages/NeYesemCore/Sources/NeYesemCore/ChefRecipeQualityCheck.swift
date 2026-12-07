import Foundation

/// Deterministic sanity checks for an AI Chef recipe. When a recipe fails, the app asks the
/// model once more with `correctionPrompt(for:)` and keeps the better of the two answers.
public enum ChefRecipeQualityCheck {
    public enum Issue: Equatable, Sendable {
        /// Fewer than `minIngredients` ingredients.
        case tooFewIngredients(count: Int)
        /// Step count outside `stepRange`.
        case stepCount(count: Int)
        /// Steps too short to be useful ("Pişir.").
        case trivialSteps(count: Int)
        /// The step timers add up to clearly more than the stated total time.
        case implausibleTime(statedMinutes: Int, timerMinutes: Int)
        /// Listed ingredients never mentioned in any step.
        case unusedIngredients([String])
        /// Ingredients neither in the pantry, nor basic staples, nor flagged as missing
        /// (or any non-pantry ingredient when the user wants only what they have).
        case unexpectedIngredients([String])
    }

    public static let minIngredients = 3
    public static let stepRange = 4...14
    public static let minStepLength = 15
    /// Timers may overlap and be rounded, so only a clear excess counts.
    public static let timeToleranceFactor = 1.5
    public static let timeToleranceMinutes = 10

    /// - Parameters:
    ///   - pantry: names the user has (selected pantry items and leftovers).
    ///   - flaggedMissing: names the model itself marked as missing (`flaggedMissing(inChefJSON:)`).
    ///   - onlyWhatIHave: when true, flagging does not excuse a non-pantry ingredient.
    public static func issues(
        in recipe: Recipe,
        pantry: [String],
        flaggedMissing: [String] = [],
        onlyWhatIHave: Bool = false,
        staples: Set<String> = AIResponseParser.pantryStaples
    ) -> [Issue] {
        var found: [Issue] = []
        if recipe.ingredients.count < minIngredients {
            found.append(.tooFewIngredients(count: recipe.ingredients.count))
        }
        if !stepRange.contains(recipe.steps.count) {
            found.append(.stepCount(count: recipe.steps.count))
        }
        let trivial = recipe.steps.filter {
            $0.instruction.trimmingCharacters(in: .whitespacesAndNewlines).count < minStepLength
        }.count
        if trivial > 0 { found.append(.trivialSteps(count: trivial)) }

        let timerMinutes = Int((Double(recipe.steps.compactMap(\.timerSeconds).reduce(0, +)) / 60).rounded(.up))
        let allowed = Int(Double(recipe.cookingTimeMinutes) * timeToleranceFactor) + timeToleranceMinutes
        if timerMinutes > allowed {
            found.append(.implausibleTime(statedMinutes: recipe.cookingTimeMinutes, timerMinutes: timerMinutes))
        }

        let unused = unusedIngredients(in: recipe, staples: staples)
        if !unused.isEmpty { found.append(.unusedIngredients(unused)) }

        let unexpected = unexpectedIngredients(
            in: recipe, pantry: pantry, flaggedMissing: flaggedMissing,
            onlyWhatIHave: onlyWhatIHave, staples: staples
        )
        if !unexpected.isEmpty { found.append(.unexpectedIngredients(unexpected)) }
        return found
    }

    /// Non-optional, non-staple ingredients whose name never (loosely) appears in the steps.
    static func unusedIngredients(in recipe: Recipe, staples: Set<String>) -> [String] {
        let stepsText = " " + recipe.steps.map { TextSearch.fold($0.instruction) }.joined(separator: " ") + " "
        return recipe.ingredients
            .filter { !$0.isOptional }
            .map(\.name)
            .filter { name in
                let normalized = TextNormalizer.normalizeIngredient(name)
                return !staples.contains(normalized) && !isMentioned(normalized, in: stepsText)
            }
    }

    /// Loose match: any word of the name (≥ 3 letters), with its last two letters dropped for
    /// longer words, appears at the start of a word in the steps ("domates" → "domatesleri").
    static func isMentioned(_ name: String, in foldedText: String) -> Bool {
        let words = TextSearch.fold(name)
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
        let stems = words.filter { $0.count >= 3 }.map { word in
            word.count >= 6 ? String(word.prefix(word.count - 2)) : word
        }
        guard !stems.isEmpty else { return true }
        let separators = CharacterSet.letters.union(.decimalDigits).inverted
        let tokens = foldedText.components(separatedBy: separators).filter { !$0.isEmpty }
        return stems.contains { stem in tokens.contains { $0.hasPrefix(stem) } }
    }

    static func unexpectedIngredients(
        in recipe: Recipe,
        pantry: [String],
        flaggedMissing: [String],
        onlyWhatIHave: Bool,
        staples: Set<String>
    ) -> [String] {
        let owned = Set(pantry.map(TextNormalizer.normalizeIngredient).filter { !$0.isEmpty })
        let flagged = Set(flaggedMissing.map(TextNormalizer.normalizeIngredient))
        return recipe.ingredients
            .filter { !$0.isOptional }
            .map { TextNormalizer.normalizeIngredient($0.name) }
            .filter { name in
                guard !staples.contains(name) else { return false }
                if IngredientMatcher.isSatisfied(name, byAnyOf: owned) { return false }
                if onlyWhatIHave { return true }
                return !flagged.contains(name)
            }
    }

    /// Instruction appended to the original request for the single corrective retry.
    public static func correctionPrompt(for issues: [Issue]) -> String {
        let lines = issues.map { issue -> String in
            switch issue {
            case let .tooFewIngredients(count):
                return "- Only \(count) ingredients: use at least \(minIngredients)."
            case let .stepCount(count):
                return "- \(count) steps: write between \(stepRange.lowerBound) and \(stepRange.upperBound) steps."
            case let .trivialSteps(count):
                return "- \(count) steps are too short: every step needs heat level, time and a doneness cue."
            case let .implausibleTime(stated, timers):
                return "- Step timers add up to \(timers) min but cookingTimeMinutes is \(stated): make them consistent."
            case let .unusedIngredients(names):
                return "- Never used in the steps: \(names.joined(separator: ", ")). Use them in a step or remove them."
            case let .unexpectedIngredients(names):
                return "- Not in the user's inventory: \(names.joined(separator: ", ")). "
                    + "Remove them, or mark them source \"missing\" and list them in missingIngredients."
            }
        }
        return "Your previous answer had problems. Write the recipe again, fixing these:\n"
            + lines.joined(separator: "\n")
    }

    /// Names the model marked as missing: its `missingIngredients` list plus ingredients with
    /// `source == "missing"`. Empty when the answer is not readable JSON.
    public static func flaggedMissing(inChefJSON text: String) -> [String] {
        guard let json = AIResponseParser.extractJSON(text),
              let data = json.data(using: .utf8),
              let dto = try? JSONDecoder().decode(FlaggedDTO.self, from: data) else { return [] }
        var names = dto.missingIngredients ?? []
        for ingredient in dto.ingredients ?? [] where TextNormalizer.normalize(ingredient.source ?? "") == "missing" {
            if let name = ingredient.normalizedName ?? ingredient.name { names.append(name) }
        }
        var seen: Set<String> = []
        return names
            .map(TextNormalizer.normalizeIngredient)
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// Lenient: a field of an unexpected type is treated as absent instead of failing the whole answer.
    private struct FlaggedDTO: Decodable {
        struct Ingredient: Decodable {
            let name: String?
            let normalizedName: String?
            let source: String?

            private enum CodingKeys: String, CodingKey { case name, normalizedName, source }

            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? nil
                normalizedName = (try? c.decodeIfPresent(String.self, forKey: .normalizedName)) ?? nil
                source = (try? c.decodeIfPresent(String.self, forKey: .source)) ?? nil
            }
        }

        let ingredients: [Ingredient]?
        let missingIngredients: [String]?

        private enum CodingKeys: String, CodingKey { case ingredients, missingIngredients }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            ingredients = (try? c.decodeIfPresent([Ingredient].self, forKey: .ingredients)) ?? nil
            missingIngredients = (try? c.decodeIfPresent([String].self, forKey: .missingIngredients)) ?? nil
        }
    }
}
