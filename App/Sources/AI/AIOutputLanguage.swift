import NeYesemCore

/// Extra prompt lines that switch AI answers to English when the app runs in English.
/// Ingredient names stay Turkish everywhere they feed pantry matching.
enum AIOutputLanguage {
    static var isEnglish: Bool { ContentLocale.current == .en }

    /// Şef chat: answer in English with English headings.
    static var chatRule: String {
        guard isEnglish else { return "" }
        return """

        Language override: the user reads the app in English. Answer in English instead of Turkish, \
        with "Ingredients:" and "Method:" as the recipe headings and US kitchen measures in \
        parentheses next to grams or ml (e.g. "- 200 g rice (1 cup)").
        """
    }
}
