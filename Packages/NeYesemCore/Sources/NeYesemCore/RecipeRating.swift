import Foundation

/// The user's verdict on a recipe they cooked ("Beğendim" / "Beğenmedim"). Device only.
public enum RecipeRating: String, Codable, CaseIterable, Sendable {
    case liked
    case disliked
}

/// "En çok beğendiklerin": liked recipes, the ones cooked most often first, then the most
/// recently cooked, then by title so the order is stable.
public enum RecipeRatingRanking {
    public static func mostLiked(
        ratings: [String: RecipeRating],
        cookLog: [CookLogEntry],
        recipes: [Recipe],
        limit: Int = 10
    ) -> [Recipe] {
        let liked = Set(ratings.compactMap { $0.value == .liked ? $0.key : nil })
        guard !liked.isEmpty, limit > 0 else { return [] }
        var counts: [String: Int] = [:]
        var lastCooked: [String: Date] = [:]
        for entry in cookLog where liked.contains(entry.recipeId) {
            counts[entry.recipeId, default: 0] += 1
            lastCooked[entry.recipeId] = max(lastCooked[entry.recipeId] ?? .distantPast, entry.cookedAt)
        }
        let candidates = recipes.filter { liked.contains($0.id) }
        let sorted = candidates.sorted { lhs, rhs in
            let lc = counts[lhs.id] ?? 0
            let rc = counts[rhs.id] ?? 0
            if lc != rc { return lc > rc }
            let ld = lastCooked[lhs.id] ?? .distantPast
            let rd = lastCooked[rhs.id] ?? .distantPast
            if ld != rd { return ld > rd }
            return lhs.title < rhs.title
        }
        // A recipe id can appear twice (catalog + saved copy); keep the first.
        var seen = Set<String>()
        return Array(sorted.filter { seen.insert($0.id).inserted }.prefix(limit))
    }
}

/// Encodes the ratings map for UserDefaults; unknown values are dropped on decode.
public enum RecipeRatingStorage {
    public static func encode(_ ratings: [String: RecipeRating]) -> Data? {
        try? JSONEncoder().encode(ratings.mapValues(\.rawValue))
    }

    public static func decode(_ data: Data?) -> [String: RecipeRating] {
        guard let data, let raw = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return raw.compactMapValues(RecipeRating.init(rawValue:))
    }
}
