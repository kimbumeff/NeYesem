import NeYesemCore

/// Extra prompt lines that switch AI answers to English when the app runs in English.
/// Ingredient names stay Turkish everywhere they feed pantry matching.
enum AIOutputLanguage {
    static var isEnglish: Bool { ContentLocale.current == .en }

    /// Şef chat: answer in English with English headings.
    static var chatRule: String {
        guard isEnglish else { return "" }
        return """

        Language override: the English app name is CraveCue. The user reads the app in English. Answer in English instead of Turkish, \
        with "Ingredients:" and "Method:" as the recipe headings and US kitchen measures in \
        parentheses next to grams or ml (e.g. "- 200 g rice (1 cup)").
        """
    }

    /// AI Chef recipe JSON.
    static var recipeRule: String {
        guard isEnglish else { return "" }
        return """

        Language override: write title, description, steps and warnings in English. Keep every \
        ingredient "name" and "normalizedName" in Turkish exactly as the rules above say, because \
        the app matches them against the pantry.
        """
    }

    /// Dish analysis JSON.
    static var dishRule: String {
        guard isEnglish else { return "" }
        return """

        Language override: write dishName, portion and tips in English. Keep mainIngredients as \
        lowercase Turkish names.
        """
    }

    /// Weekly menu: the per-day "reason" sentence.
    static var mealPlanRule: String {
        guard isEnglish else { return "" }
        return """

        Language override: write each "reason" as one short English sentence instead of Turkish.
        """
    }

    /// Recipe import: the saved recipe's text.
    static var importRule: String {
        guard isEnglish else { return "" }
        return """

        Language override: write title, description, steps and warnings in English. Keep every \
        ingredient "name" and "normalizedName" in Turkish exactly as the rules above say, because \
        the app matches them against the pantry.
        """
    }
}
