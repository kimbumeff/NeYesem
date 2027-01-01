import Foundation

// MARK: - Input

/// What the user pasted into "Tarif içe aktar": a link to fetch, or recipe text for the AI.
public enum RecipeImportInput: Equatable, Sendable {
    case url(URL)
    case text(String)

    /// Longer pasted text is cut before it is sent to the model.
    public static let maxTextLength = 12_000
    /// A short share text ("Harika tarif! https://…") with exactly one link is treated as that link.
    static let maxShareTextLength = 300

    /// `nil` for empty input. Plain `http` links are upgraded to `https`; bare "www." hosts get `https://`.
    public static func classify(_ raw: String) -> RecipeImportInput? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let tokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        if tokens.count == 1, let url = webURL(tokens[0]) { return .url(url) }
        if trimmed.count <= maxShareTextLength {
            let links = tokens.compactMap { token -> URL? in
                let lowered = token.lowercased()
                guard lowered.hasPrefix("http://") || lowered.hasPrefix("https://") || lowered.hasPrefix("www.") else {
                    return nil
                }
                return webURL(token)
            }
            if links.count == 1, let link = links.first { return .url(link) }
        }
        return .text(String(trimmed.prefix(maxTextLength)))
    }

    /// An `https` URL with a dotted host, or `nil`.
    public static func webURL(_ token: String) -> URL? {
        var candidate = token.trimmingCharacters(in: CharacterSet(charactersIn: "<>()[]\"'.,;"))
        let lowered = candidate.lowercased()
        if lowered.hasPrefix("http://") {
            candidate = "https://" + String(candidate.dropFirst("http://".count))
        } else if lowered.hasPrefix("www.") {
            candidate = "https://" + candidate
        }
        guard candidate.lowercased().hasPrefix("https://"),
              let url = URL(string: candidate),
              url.scheme?.lowercased() == "https",
              let host = url.host, host.contains("."), !host.hasPrefix("."), !host.hasSuffix(".") else { return nil }
        return url
    }
}

// MARK: - Imported data

/// A recipe as read from a web page (schema.org JSON-LD), before it becomes an app `Recipe`.
public struct ImportedRecipeData: Equatable, Sendable {
    public let title: String
    public let summary: String
    public let servings: Int?
    public let totalMinutes: Int?
    public let ingredientLines: [String]
    public let steps: [String]
    /// `recipeCategory` and `keywords` values, used to pick a `RecipeCategory`.
    public let categoryHints: [String]

    static let maxIngredients = 40
    static let maxSteps = 30
    static let maxStepLength = 800
    static let maxTitleLength = 80
    static let maxSummaryLength = 220

    public init(
        title: String,
        summary: String = "",
        servings: Int? = nil,
        totalMinutes: Int? = nil,
        ingredientLines: [String],
        steps: [String],
        categoryHints: [String] = []
    ) {
        self.title = title
        self.summary = summary
        self.servings = servings
        self.totalMinutes = totalMinutes
        self.ingredientLines = ingredientLines
        self.steps = steps
        self.categoryHints = categoryHints
    }

    /// Enough to show a preview without the AI: a name, ingredients and steps.
    public var isUsable: Bool {
        !title.isEmpty && !ingredientLines.isEmpty && !steps.isEmpty
    }

    /// The app recipe. Values are clamped to what the custom recipe editor accepts
    /// (1-600 minutes, 1-20 servings); unknown time is 30 minutes, unknown servings 2.
    public func makeRecipe(id: String) -> Recipe {
        let ingredients = Array(ingredientLines.compactMap(IngredientLineParser.parse).prefix(Self.maxIngredients))
        let recipeSteps = steps
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(Self.maxSteps)
            .map { RecipeStep(instruction: String($0.prefix(Self.maxStepLength))) }
        let minutes = min(max(totalMinutes ?? 0, 0), 600)
        let time = minutes > 0 ? minutes : 30
        return Recipe(
            id: id,
            title: String(title.prefix(Self.maxTitleLength)),
            summary: Self.shortSummary(summary),
            category: RecipeImportCategory.guess(title: title, hints: categoryHints),
            cookingTimeMinutes: time,
            difficulty: Self.difficulty(minutes: time, ingredientCount: ingredients.count),
            servings: min(max(servings ?? 2, 1), 20),
            ingredients: ingredients,
            steps: Array(recipeSteps)
        )
    }

    static func shortSummary(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxSummaryLength else { return trimmed }
        return String(trimmed.prefix(maxSummaryLength - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }

    static func difficulty(minutes: Int, ingredientCount: Int) -> Difficulty {
        if minutes >= 90 || ingredientCount > 15 { return .hard }
        if minutes <= 30 && ingredientCount <= 8 { return .easy }
        return .medium
    }
}

// MARK: - Category

/// Picks a `RecipeCategory` from schema.org hints and the title ("Mercimek Çorbası" → çorba).
public enum RecipeImportCategory {
    /// Earlier rules win, so "Makarna Salatası" is a salad. Keywords are ASCII-folded; words of
    /// four letters or fewer only match whole tokens, longer ones also as a prefix ("çorbası").
    static let rules: [(RecipeCategory, [String])] = [
        (.corba, ["corba", "soup", "tarhana"]),
        (.salata, ["salata", "salad", "piyaz", "kisir"]),
        (.tatli, ["tatli", "dessert", "kek", "kurabiye", "sutlac", "muhallebi", "baklava", "revani", "helva",
                  "puding", "cheesecake", "tiramisu", "brownie", "sufle", "dondurma", "kazandibi", "lokma",
                  "tulumba", "cake", "cookie", "magnolia", "trilece", "profiterol", "kunefe", "asure"]),
        (.makarna, ["makarna", "spagetti", "spaghetti", "penne", "noodle", "eriste", "lazanya", "lasagna",
                    "manti", "fettuccine", "linguine"]),
        (.kahvalti, ["kahvalti", "breakfast", "omlet", "menemen", "pisi", "gozleme", "krep", "pankek",
                     "pancake", "kahvaltilik"]),
        (.icecek, ["icecek", "drink", "beverage", "smoothie", "limonata", "ayran", "kokteyl", "cocktail",
                   "serbet", "milkshake", "latte", "boza", "salep", "cay", "kahvesi", "kahve"]),
        (.atistirmalik, ["atistirmalik", "snack", "borek", "boreg", "pogaca", "aperatif", "meze", "appetizer",
                         "kraker", "cips", "kurabiye"])
    ]

    public static func guess(title: String, hints: [String]) -> RecipeCategory {
        for source in [hints.joined(separator: " "), title] {
            if let category = match(source) { return category }
        }
        return .anaYemek
    }

    static func match(_ text: String) -> RecipeCategory? {
        let tokens = TextSearch.fold(text)
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
        guard !tokens.isEmpty else { return nil }
        for (category, keywords) in rules {
            for keyword in keywords where tokens.contains(where: { matches($0, keyword) }) {
                return category
            }
        }
        return nil
    }

    static func matches(_ token: String, _ keyword: String) -> Bool {
        token == keyword || (keyword.count >= 5 && token.hasPrefix(keyword))
    }
}

extension ImportedRecipeData {
    /// Accept a complete titled list only. Never discard ambiguous ingredient lines.
    public static func fromNote(_ text: String) -> Self? {
        guard text.count < RecipeImportInput.maxTextLength else { return nil }
        let lines = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard lines.count >= 5, lines.count <= maxIngredients + maxSteps + 3,
              lines[0].count <= maxTitleLength, lines[0].contains(where: \.isLetter) else { return nil }
        func heading(_ line: String) -> String {
            TextSearch.fold(line.trimmingCharacters(in: CharacterSet(charactersIn: ": ")))
        }
        let starts = lines.indices.filter { ["malzemeler", "ingredients"].contains(heading(lines[$0])) }
        let methods = lines.indices.filter {
            ["yapilisi", "hazirlanisi", "instructions", "directions", "method"].contains(heading(lines[$0]))
        }
        guard starts == [1], methods.count == 1, let divider = methods.first, divider > 2 else { return nil }
        let items = Array(lines[2..<divider])
        let steps = Array(lines.dropFirst(divider + 1))
        guard items.count <= maxIngredients, (1...maxSteps).contains(steps.count),
              items.allSatisfy({ line in
                  !line.contains(where: { "()[];,".contains($0) }) &&
                  !line.hasSuffix(":") && IngredientLineParser.parse(line) != nil
              }),
              steps.allSatisfy({ $0.count <= maxStepLength && $0.contains(where: \.isLetter) }) else { return nil }
        return Self(title: lines[0], ingredientLines: items, steps: steps)
    }
}
