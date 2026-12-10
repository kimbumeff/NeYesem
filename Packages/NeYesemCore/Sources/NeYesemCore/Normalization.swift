import Foundation

// MARK: - Text normalization

public enum TextNormalizer {
    /// Canonical spellings for common variants. Keys must already be `normalize`d.
    static let aliases: [String: String] = [
        "kuru soğan": "soğan",
        "yumurtalar": "yumurta",
        "domatesler": "domates",
        "zeytin yağı": "zeytinyağı",
        "sızma zeytinyağı": "zeytinyağı",
        "tere yağı": "tereyağı",
        "salça": "domates salçası",
        "ayçiçek yağı": "sıvı yağ",
        "ayçiçeği yağı": "sıvı yağ",
        "mısırözü yağı": "sıvı yağ",
        "kaşar": "kaşar peyniri",
        "toz biber": "pul biber",
        "sarımsaklar": "sarımsak",
        "patatesler": "patates",
        "spagetti": "makarna",
        "penne": "makarna",
        // Pantry product names → the name recipes use.
        "tam yağlı süt": "süt",
        "yarım yağlı süt": "süt",
        "yağlı süt": "süt",
        "yağsız süt": "süt",
        "light süt": "süt",
        "laktozsuz süt": "süt",
        "günlük süt": "süt",
        "pastörize süt": "süt",
        "uht süt": "süt",
        "inek sütü": "süt",
        "yulaf ezmesi": "yulaf",
        "yulaf gevreği": "yulaf",
        "yeşil soğan": "taze soğan",
        "ton balığı konservesi": "ton balığı",
        "konserve ton balığı": "ton balığı",
        "ton balık": "ton balığı",
        "tavuk göğüs": "tavuk göğsü",
        "tavuk göğüs eti": "tavuk göğsü",
        "isot": "pul biber",
        "isot biber": "pul biber",
        "kırmızı pul biber": "pul biber",
        "acı pul biber": "pul biber",
        "kırmızı toz biber": "pul biber",
        // "kara biber" must not fall back to its head word "biber" (sivri biber): recipes say
        // "karabiber" in 126 of 305 recipes. A bare "yağ" in the pantry is cooking oil.
        "kara biber": "karabiber",
        "siyah biber": "karabiber",
        "toz karabiber": "karabiber",
        "çekilmiş karabiber": "karabiber",
        "tane karabiber": "karabiber",
        "yağ": "sıvı yağ",
        "bitkisel yağ": "sıvı yağ",
        "ayçiçekyağı": "sıvı yağ"
    ]

    /// Leading brand words removed from pantry names ("Pınar süt" → "süt").
    /// Stored already `normalize`d and without apostrophes; multi-word brands are listed first.
    static let brands: [String] = [
        "nuhun ankara", "nuh un ankara",
        "pınar", "pinar", "sütaş", "sutas", "torku", "ülker", "ulker", "eti", "tat", "tamek", "dimes",
        "bizim", "komili", "sek", "içim", "icim", "banvit", "keskinoğlu", "filiz", "nuhun", "barilla",
        "tariş", "yudum", "burcu", "tukaş", "dardanel", "superfresh", "knorr", "doğanay", "bağdat",
        "sırma", "erikli", "hayat", "muratbey", "tikveşli", "danone", "president", "kerevitaş",
        "piyale", "oba", "söke", "duru", "reis", "koska", "uno", "namet", "şenpiliç", "beypiliç",
        "aytaç", "polonez", "ekici", "yörsan", "mis", "altınkılıç", "kemal kükrer"
    ]

    /// Canonical ingredient vocabulary: every bundled-recipe ingredient name plus common pantry
    /// staples. Used by the fallback in `normalizeIngredient` and kept free of alias keys.
    static let knownIngredients: Set<String> = Set(aliases.values).union([
        "bal", "beyaz peynir", "biber", "biber salçası", "bulgur", "ceviz", "domates", "domates salçası",
        "fındık", "havuç", "irmik", "kabartma tozu", "kakao", "karabiber", "kaşar peyniri", "kekik",
        "kimyon", "kuru fasulye", "kırmızı mercimek", "kıyma", "limon", "makarna", "mantar", "marul",
        "maydanoz", "muz", "mısır", "nane", "nohut", "patates", "pirinç", "pirinç unu", "pul biber",
        "salatalık", "sarımsak", "sivri biber", "soğan", "su", "sucuk", "süt", "sıvı yağ", "tavuk göğsü",
        "taze fasulye", "taze soğan", "tereyağı", "ton balığı", "tuz", "un", "vanilya", "yoğurt", "yulaf",
        "yumurta", "zeytinyağı", "ıspanak", "şehriye", "şeker", "nar ekşisi", "roka", "sirke",
        "süzme yoğurt", "peynir", "tavuk", "mercimek", "yeşil mercimek", "fasulye", "ekmek", "krema",
        "kaymak", "labne", "ayran", "reçel", "zeytin", "pekmez", "tahin", "kahve", "çay", "maya",
        "hindi", "balık", "somon", "kuşbaşı", "patlıcan", "kabak", "lahana", "pırasa", "brokoli",
        "elma", "portakal", "çilek", "lor", "kefir", "dereotu", "toz şeker"
    ])

    /// Lowercases with Turkish rules (I→ı, İ→i), trims and collapses whitespace.
    public static func normalize(_ text: String) -> String {
        // Character-level mapping avoids Foundation canonical-equivalence surprises with İ (U+0130).
        let turkishSafe = String(text.map { character -> Character in
            switch character {
            case "I": return "ı"
            case "İ": return "i"
            default: return character
            }
        }).lowercased()
        return turkishSafe
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    /// Normalizes and maps a free-text name to the canonical ingredient vocabulary:
    /// 1. `normalize` (Turkish lowercase, whitespace) and `strippingPunctuation` ("Süt." → "süt"),
    /// 2. leading brand words removed ("Pınar süt" → "süt"),
    /// 3. alias lookup ("tam yağlı süt" → "süt"),
    /// 4. fallback for unknown names: the longest known ingredient that ends the name as whole
    ///    word(s) ("altınkılıç süt" → "süt"). Turkish noun phrases put the head last, so a
    ///    known head is kept while unknown leading words (brands, descriptors) are dropped.
    /// The result is idempotent: `normalizeIngredient(normalizeIngredient(x)) == normalizeIngredient(x)`.
    public static func normalizeIngredient(_ text: String) -> String {
        let base = strippingBrand(strippingPunctuation(normalize(text)))
        if let alias = aliases[base] { return alias }
        if knownIngredients.contains(base) { return base }
        if let head = longestKnownSuffix(of: base) { return aliases[head] ?? head }
        return base
    }

    /// Removes punctuation: apostrophes are dropped ("nuh'un" → "nuhun"), any other character
    /// that is not a letter, digit or whitespace becomes a space. Whitespace is collapsed.
    public static func strippingPunctuation(_ text: String) -> String {
        var output = ""
        for character in text {
            if apostrophes.contains(character) { continue }
            if character.isLetter || character.isNumber || character.isWhitespace {
                output.append(character)
            } else {
                output.append(" ")
            }
        }
        return output.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Removes known brand words from the start of an already normalized name.
    /// A brand is only removed when something is left ("eti" alone stays "eti").
    public static func strippingBrand(_ normalized: String) -> String {
        var tokens = normalized.split(separator: " ").map(String.init)
        var removed = true
        while removed {
            removed = false
            for brand in brandTokenLists where tokens.count > brand.count && Array(tokens.prefix(brand.count)) == brand {
                tokens = Array(tokens.dropFirst(brand.count))
                removed = true
                break
            }
        }
        return tokens.joined(separator: " ")
    }

    static let apostrophes: Set<Character> = ["'", "’", "‘", "`", "´"]

    /// Brands split into words, longest first so "nuhun ankara" wins over "nuhun".
    static let brandTokenLists: [[String]] = brands
        .map { $0.split(separator: " ").map(String.init) }
        .sorted { $0.count > $1.count }

    /// Longest known ingredient that is a whole-word suffix of a multi-word name.
    static func longestKnownSuffix(of name: String) -> String? {
        let tokens = name.split(separator: " ").map(String.init)
        guard tokens.count > 1 else { return nil }
        for start in 1..<tokens.count {
            let candidate = tokens[start...].joined(separator: " ")
            if knownIngredients.contains(candidate) { return candidate }
        }
        return nil
    }

    /// Uppercases the first letter using Turkish rules (i→İ, ı→I).
    public static func capitalizedTurkish(_ text: String) -> String {
        guard let first = text.first else { return text }
        let head: String
        switch first {
        case "i": head = "İ"
        case "ı": head = "I"
        default: head = String(first).uppercased()
        }
        return head + text.dropFirst()
    }

    /// True when `phrase` appears in `text` as whole word(s), e.g. "un" in "galeta un" but not in "tuzsuz".
    public static func containsWord(_ text: String, _ phrase: String) -> Bool {
        guard !phrase.isEmpty else { return false }
        let padded = " \(text) "
        return padded.contains(" \(phrase) ")
    }
}

// MARK: - Quantity parsing

public struct ParsedItem: Equatable, Sendable {
    public let name: String
    public let quantity: Double?
    public let unit: MeasureUnit?

    public init(name: String, quantity: Double?, unit: MeasureUnit?) {
        self.name = name
        self.quantity = quantity
        self.unit = unit
    }
}

public enum QuantityParser {
    static let unitWords: [String: MeasureUnit] = [
        "l": .litre, "lt": .litre, "litre": .litre, "litro": .litre,
        "ml": .mililitre, "mililitre": .mililitre,
        "g": .gram, "gr": .gram, "gram": .gram,
        "kg": .kilogram, "kilo": .kilogram, "kilogram": .kilogram,
        "adet": .adet, "tane": .adet,
        "paket": .paket, "pk": .paket,
        "demet": .demet
    ]

    /// Parses free text like "2L süt", "2000 ml süt", "Domates 1,5 kg", "1.000 g un" or "Yoğurt".
    /// Quantity and unit stay `nil` unless they are explicitly present — never invented.
    /// Punctuation around tokens is ignored ("Süt, 2L"). For grams and millilitres a dot followed by
    /// exactly three digits is a thousands separator ("1.000 g" = 1 kg); otherwise it is a decimal point.
    public static func parse(_ text: String) -> ParsedItem? {
        let edgePunctuation = CharacterSet(charactersIn: ",;:.!?()[]\"'")
        let tokens = TextNormalizer.normalize(text)
            .split(separator: " ")
            .map { String($0).trimmingCharacters(in: edgePunctuation) }
            .filter { !$0.isEmpty }
        var nameTokens: [String] = []
        var quantity: Double?
        var unit: MeasureUnit?
        var index = 0

        while index < tokens.count {
            let token = tokens[index]
            if quantity == nil, let number = splitNumber(token) {
                let parsedUnit: MeasureUnit
                if let inlineUnit = number.unit {
                    parsedUnit = inlineUnit
                } else if index + 1 < tokens.count, let next = unitWords[tokens[index + 1]] {
                    parsedUnit = next
                    index += 1
                } else {
                    parsedUnit = .adet
                }
                unit = parsedUnit
                if parsedUnit == .gram || parsedUnit == .mililitre, let grouped = thousandsValue(number.digits) {
                    quantity = grouped
                } else {
                    quantity = number.value
                }
            } else {
                nameTokens.append(token)
            }
            index += 1
        }

        let name = TextNormalizer.normalizeIngredient(nameTokens.joined(separator: " "))
        guard !name.isEmpty else { return nil }
        let (q, u) = canonicalize(quantity, unit)
        return ParsedItem(name: name, quantity: q, unit: u)
    }

    /// Splits "2l" / "1,5" / "500g" into number + optional unit. Returns nil if not numeric.
    private static func splitNumber(_ token: String) -> (value: Double, unit: MeasureUnit?, digits: String)? {
        let digits = String(token.prefix(while: { $0.isNumber || $0 == "," || $0 == "." }))
        guard !digits.isEmpty,
              let value = Double(digits.replacingOccurrences(of: ",", with: ".")) ?? thousandsValue(digits) else {
            return nil
        }
        let suffix = String(token.dropFirst(digits.count))
        if suffix.isEmpty { return (value, nil, digits) }
        guard let unit = unitWords[suffix] else { return nil }
        return (value, unit, digits)
    }

    /// "1.000" → 1000, "12.500" → 12500; nil unless every group after the first has exactly 3 digits.
    static func thousandsValue(_ digits: String) -> Double? {
        let groups = digits.split(separator: ".", omittingEmptySubsequences: false)
        guard groups.count >= 2,
              let first = groups.first, (1...3).contains(first.count),
              groups.dropFirst().allSatisfy({ $0.count == 3 }),
              groups.allSatisfy({ group in group.allSatisfy { $0.isASCII && $0.isNumber } }) else {
            return nil
        }
        return Double(groups.joined())
    }

    /// Converts large metric amounts to the bigger unit (2000 ml → 2 L, 1500 g → 1,5 kg).
    static func canonicalize(_ quantity: Double?, _ unit: MeasureUnit?) -> (Double?, MeasureUnit?) {
        guard let quantity, let unit else { return (quantity, unit) }
        switch unit {
        case .mililitre where quantity >= 1000: return (quantity / 1000, .litre)
        case .gram where quantity >= 1000: return (quantity / 1000, .kilogram)
        default: return (quantity, unit)
        }
    }
}

// MARK: - Formatting

public enum QuantityFormatter {
    /// "1,5 kg", "2 L", "3 adet". Returns nil when quantity is unknown.
    public static func format(_ quantity: Double?, _ unit: MeasureUnit?) -> String? {
        guard let quantity else { return nil }
        let number = formatNumber(quantity)
        guard let unit else { return number }
        return "\(number) \(unit.displayName)"
    }

    /// Rounds to two decimals first, then drops the fraction when the rounded value is whole
    /// (0.7 L + 300 ml = 0.9999… L shows "1", not "1,0").
    static func formatNumber(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded.rounded() == rounded, abs(rounded) < 1e9 {
            return String(Int(rounded))
        }
        return String(rounded).replacingOccurrences(of: ".", with: ",")
    }
}

// MARK: - Category guessing

public enum CategoryGuesser {
    /// Ordered: earlier entries win. Matching is whole-word on the normalized name.
    static let rules: [(FoodCategory, [String])] = [
        (.balikDeniz, ["balık", "balığı", "somon", "hamsi", "levrek", "çipura", "karides", "midye", "kalamar", "uskumru"]),
        (.etTavuk, ["et", "kıyma", "tavuk", "but", "göğsü", "kuşbaşı", "sucuk", "pastırma", "köfte", "hindi", "bonfile", "kanat", "salam", "sosis",
                       "ciğer", "ciğeri", "kavurma", "antrikot"]),
        (.sutUrunleri, ["süt", "yoğurt", "peynir", "peyniri", "kaşar", "lor", "tereyağı", "krema", "kaymak", "labne", "ayran"]),
        (.kahvaltilik, ["zeytin", "bal", "reçel", "pekmez", "tahin", "yumurta", "fındık ezmesi"]),
        (.bakliyat, ["mercimek", "nohut", "fasulye", "barbunya", "bezelye", "börülce", "bakla", "maş fasulyesi"]),
        (.kuruGida, ["makarna", "pirinç", "bulgur", "şehriye", "erişte", "yulaf", "irmik", "kuskus", "tarhana", "buğday"]),
        (.firin, ["ekmek", "lavaş", "yufka", "simit", "pide", "tortilla", "galeta", "hamburger ekmeği"]),
        (.tatliMalzemeleri, ["kakao", "çikolata", "vanilya", "vanilin", "kabartma tozu", "jelatin", "pudra şekeri",
                              "hindistan cevizi", "nişasta", "mısır nişastası", "buğday nişastası", "karbonat",
                              "gül suyu", "gül yaprağı"]),
        (.atistirmalik, ["cips", "kraker", "bisküvi", "kuruyemiş", "ceviz", "badem", "fındık", "leblebi",
                          "çam fıstığı", "antep fıstığı", "fıstık", "kaju", "kuş üzümü"]),
        (.icecek, ["su", "maden suyu", "meyve suyu", "çay", "kahve", "gazoz", "kola", "salep"]),
        (.temelMalzemeler, ["tuz", "şeker", "un", "sıvı yağ", "zeytinyağı", "sirke", "salça", "domates salçası", "biber salçası", "karabiber", "pul biber", "kimyon", "nane", "kekik", "maya", "soya sosu",
                                "tarçın", "sumak", "karanfil", "yenibahar", "zerdeçal", "köri", "susam", "haşhaş",
                                "çörek otu", "nar ekşisi", "limon tuzu", "isot", "kuru nane", "defne yaprağı",
                                "toz biber", "hardal", "ketçap", "mayonez", "bulyon", "safran", "zahter"]),
        (.sebzeMeyve, ["domates", "biber", "soğan", "sarımsak", "patates", "havuç", "salatalık", "patlıcan", "kabak", "ıspanak", "marul", "maydanoz", "dereotu", "limon", "elma", "muz", "portakal", "mantar", "brokoli", "lahana", "pırasa", "taze fasulye", "roka", "avokado", "çilek", "nar", "kereviz", "turp", "mısır",
                       "karnabahar", "pırasa", "pancar", "enginar", "bamya", "bakla", "bal kabağı", "tatlı patates",
                       "kuşkonmaz", "zencefil", "fesleğen", "biberiye", "semizotu", "pazı", "tere", "armut",
                       "ayva", "kiraz", "vişne", "kayısı", "şeftali", "nektarin", "erik", "incir", "karpuz",
                       "kavun", "mandalina", "greyfurt", "kivi", "ananas", "mango", "hurma", "dut",
                       "yaban mersini", "ahududu", "böğürtlen", "misket limonu", "kestane", "üzüm",
                       "ebegümeci", "kızılcık", "yer elması"])
    ]

    public static func guess(_ name: String) -> FoodCategory {
        let normalized = TextNormalizer.normalizeIngredient(name)
        // Prefer the longest matching keyword so "domates salçası" beats "domates".
        var best: (FoodCategory, Int)?
        for (category, keywords) in rules {
            for keyword in keywords where TextNormalizer.containsWord(normalized, keyword) {
                if keyword.count > (best?.1 ?? 0) {
                    best = (category, keyword.count)
                }
            }
        }
        return best?.0 ?? .diger
    }
}

// MARK: - Ingredient families

/// Decides whether a pantry item satisfies a recipe ingredient beyond exact name equality.
///
/// Rule (both names are `normalizeIngredient`d first):
/// - equal names always match;
/// - a name is a *variety* of a shorter, more generic name when the generic name ends it as whole
///   word(s) ("kırmızı mercimek" ⊃ "mercimek", "beyaz peynir" ⊃ "peynir", "sivri biber" ⊃ "biber"),
///   when its last word is the generic single word plus a possessive suffix
///   ("elma sirkesi" ⊃ "sirke", "kuzu eti" ⊃ "et"), or when the generic word is a possessive head
///   such as "tavuk" and starts it ("tavuk göğsü", "tavuk but" ⊃ "tavuk");
/// - a variety and its generic name match in both directions (pantry "mercimek" cooks a
///   "kırmızı mercimek" recipe, pantry "tavuk göğsü" cooks a "tavuk" recipe);
/// - names in `distinctVarieties` are different foods and never match their generic word
///   ("pul biber" is not "biber", "taze soğan" is not "soğan", "pirinç unu" is not "un").
/// Two different varieties of the same generic ("yeşil mercimek" vs "kırmızı mercimek") do not match.
public enum IngredientMatcher {
    static let possessiveHeads: Set<String> = ["tavuk", "hindi"]
    static let possessiveSuffixes: [String] = ["sı", "si", "su", "sü", "ı", "i", "u", "ü"]
    static let distinctVarieties: Set<String> = [
        "taze soğan", "pul biber", "toz biber", "isot biber", "kırmızı pul biber", "kırmızı toz biber",
        "acı pul biber", "biber salçası", "taze fasulye", "kuru fasulye", "kuru üzüm", "kuru domates",
        "kuru kayısı", "kuru incir", "kuru erik", "hindistan cevizi", "tatlı patates", "limon tuzu",
        "pirinç unu", "mısır unu", "nohut unu", "badem unu", "patates unu", "karabuğday unu",
        "hindistan cevizi unu", "badem sütü", "soya sütü", "yulaf sütü", "pirinç sütü",
        "hindistan cevizi sütü", "fındık sütü", "tavuk suyu", "et suyu", "tavuk bulyon", "mısır nişastası"
    ]

    /// True when the pantry item `pantryName` can stand in for the recipe ingredient `recipeName`.
    public static func matches(pantry pantryName: String, recipe recipeName: String) -> Bool {
        matchesNormalized(
            TextNormalizer.normalizeIngredient(pantryName),
            TextNormalizer.normalizeIngredient(recipeName)
        )
    }

    /// True when any of the (already normalized) owned names satisfies the normalized recipe name.
    static func isSatisfied(_ recipeName: String, byAnyOf owned: Set<String>) -> Bool {
        owned.contains(recipeName) || owned.contains { matchesNormalized($0, recipeName) }
    }

    static func matchesNormalized(_ lhs: String, _ rhs: String) -> Bool {
        guard !lhs.isEmpty, !rhs.isEmpty else { return false }
        if lhs == rhs { return true }
        return isVariety(lhs, of: rhs) || isVariety(rhs, of: lhs)
    }

    /// True when `specific` is a more specific form of `generic` (see the type documentation).
    static func isVariety(_ specific: String, of generic: String) -> Bool {
        guard !distinctVarieties.contains(specific) else { return false }
        let specificWords = specific.split(separator: " ").map(String.init)
        let genericWords = generic.split(separator: " ").map(String.init)
        guard specificWords.count > genericWords.count, let genericLast = genericWords.last else { return false }
        if Array(specificWords.suffix(genericWords.count)) == genericWords { return true }
        guard genericWords.count == 1 else { return false }
        if possessiveHeads.contains(genericLast), specificWords.first == genericLast { return true }
        if let specificLast = specificWords.last {
            return possessiveSuffixes.contains { specificLast == genericLast + $0 }
        }
        return false
    }
}

// MARK: - Search

/// Accent- and case-insensitive text search for Turkish UI ("cig kofte" finds "Çiğ Köfte").
public enum TextSearch {
    static let foldMap: [Character: Character] = [
        "ı": "i", "ğ": "g", "ş": "s", "ç": "c", "ö": "o", "ü": "u",
        "â": "a", "î": "i", "û": "u", "é": "e", "è": "e", "ê": "e", "á": "a", "à": "a", "ó": "o", "ú": "u"
    ]

    /// Turkish-lowercases (I→ı, İ→i), then folds diacritics and dotless ı to plain ASCII letters.
    public static func fold(_ text: String) -> String {
        String(TextNormalizer.normalize(text).map { foldMap[$0] ?? $0 })
    }

    /// True when `query` (folded) occurs in `text` (folded). An empty query matches everything.
    public static func matches(_ text: String, query: String) -> Bool {
        let foldedQuery = fold(query)
        guard !foldedQuery.isEmpty else { return true }
        return fold(text).contains(foldedQuery)
    }
}

// MARK: - Turkish ordering

/// Deterministic Turkish alphabetical order (a b c ç d … g ğ h ı i … o ö p … s ş t u ü …),
/// implemented without ICU so it behaves the same on iOS and Linux CI.
public enum TurkishCollation {
    static let alphabet: [Character] = Array("abcçdefgğhıijklmnoöpqrsştuüvwxyz")
    static let ranks: [Character: Int] = Dictionary(
        uniqueKeysWithValues: alphabet.enumerated().map { ($0.element, $0.offset) }
    )
    static let accentFolds: [Character: Character] = ["â": "a", "î": "i", "û": "u"]

    /// Orders by Turkish alphabet, case-insensitively; exact ties fall back to code-point order.
    public static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = sortKey(lhs)
        let right = sortKey(rhs)
        for (a, b) in zip(left, right) where a != b {
            return a < b ? .orderedAscending : .orderedDescending
        }
        if left.count != right.count {
            return left.count < right.count ? .orderedAscending : .orderedDescending
        }
        if lhs == rhs { return .orderedSame }
        return lhs < rhs ? .orderedAscending : .orderedDescending
    }

    /// Convenience for `sorted(by:)`.
    public static func areInIncreasingOrder(_ lhs: String, _ rhs: String) -> Bool {
        compare(lhs, rhs) == .orderedAscending
    }

    static func sortKey(_ text: String) -> [Int] {
        TextNormalizer.normalize(text).map { raw -> Int in
            let character = accentFolds[raw] ?? raw
            if character.isWhitespace { return 0 }
            if let digit = character.wholeNumberValue, character.isNumber { return 10 + digit }
            if let rank = ranks[character] { return 100 + rank }
            return 1_000 + Int(character.unicodeScalars.first?.value ?? 0)
        }
    }
}
