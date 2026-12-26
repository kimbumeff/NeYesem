import Foundation

/// Conservative local screening of common high-risk phrases. This is not a guarantee of safety.
public enum FoodReplyGuard {
    private static func words(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased().replacingOccurrences(of: "ı", with: "i")
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ")
    }

    public static func restrictions(_ saved: Set<Allergen>, questions: [String]) -> Set<Allergen> {
        questions.reduce(into: saved) { result, text in
            let lower = words(text)
            if lower.contains("alerji") || lower.contains("allerg") || lower.contains("intoleran") {
                result.formUnion(AllergyGuard.allergens(inText: text))
            }
        }
    }

    public static func requiresReview(_ text: String) -> Bool {
        let normalized = words(text)
        let flags = ["bozuk", "bozulmus", "kuflu", "kotu kok",
                     "cig tavuk", "az pismis tavuk", "zehirlen", "tedavi eder", "kesin kilo",
                     "alerjen icermez", "kesinlikle guvenli", "hicbir risk", "yuzde 100 guvenli",
                     "spoiled", "moldy", "mouldy", "undercooked chicken", "eat raw chicken",
                     "rotten", "guaranteed weight loss", "cures diabetes", "allergen free", "100 safe"]
        return flags.contains { normalized.contains($0) }
    }
}
