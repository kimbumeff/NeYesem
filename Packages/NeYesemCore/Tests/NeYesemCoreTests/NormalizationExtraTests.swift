import Foundation
import Testing
@testable import NeYesemCore

// Edge cases for Normalization.swift that the original suites do not cover:
// punctuation/brand stripping, the known-suffix fallback, idempotence, quantity parsing
// corner cases, formatting rounding, ingredient families, search folding and Turkish order.

@Suite("TextNormalizer – extra edge cases")
struct TextNormalizerExtraTests {
    @Test("Apostrophes are dropped, other punctuation becomes a space")
    func strippingPunctuation() {
        #expect(TextNormalizer.strippingPunctuation("Nuh'un Ankara makarna!") == "Nuhun Ankara makarna")
        #expect(TextNormalizer.strippingPunctuation("süt,yoğurt") == "süt yoğurt")
        #expect(TextNormalizer.strippingPunctuation("  (taze)  nane ") == "taze nane")
        #expect(TextNormalizer.strippingPunctuation("...") == "")
    }

    @Test("Leading brands are removed, longest brand first, but never down to nothing")
    func strippingBrand() {
        #expect(TextNormalizer.strippingBrand("pınar süt") == "süt")
        #expect(TextNormalizer.strippingBrand("pınar sütaş süt") == "süt")
        #expect(TextNormalizer.strippingBrand("nuhun ankara makarna") == "makarna")
        #expect(TextNormalizer.strippingBrand("eti") == "eti")
        #expect(TextNormalizer.strippingBrand("süt pınar") == "süt pınar")
        #expect(TextNormalizer.strippingBrand("") == "")
    }

    @Test("Brand, punctuation and case are handled together")
    func normalizeIngredientCombined() {
        #expect(TextNormalizer.normalizeIngredient("Pınar Süt.") == "süt")
        #expect(TextNormalizer.normalizeIngredient("Nuh'un Ankara Spagetti") == "makarna")
        #expect(TextNormalizer.normalizeIngredient("SIZMA ZEYTİNYAĞI") == "zeytinyağı")
    }

    @Test("Unknown descriptors before a known head are dropped (longest known suffix wins)")
    func knownSuffixFallback() {
        #expect(TextNormalizer.normalizeIngredient("köy usulü tereyağı") == "tereyağı")
        #expect(TextNormalizer.normalizeIngredient("organik kırmızı mercimek") == "kırmızı mercimek")
        #expect(TextNormalizer.normalizeIngredient("ejder meyvesi") == "ejder meyvesi")
    }

    @Test("Blank input normalizes to an empty string")
    func blankInput() {
        #expect(TextNormalizer.normalizeIngredient("   ") == "")
        #expect(TextNormalizer.normalize("\n\t") == "")
    }

    @Test(
        "normalizeIngredient is idempotent",
        arguments: ["Kuru Soğan", "Pınar Süt.", "köy usulü tereyağı", "SIZMA ZEYTİNYAĞI",
                    "ejder meyvesi", "Nuh'un Ankara Spagetti", "Yeşil Soğan", "tam yağlı süt"]
    )
    func idempotent(input: String) {
        let once = TextNormalizer.normalizeIngredient(input)
        #expect(TextNormalizer.normalizeIngredient(once) == once)
    }

    @Test("containsWord needs a non-empty phrase on word boundaries")
    func containsWordEdges() {
        #expect(!TextNormalizer.containsWord("", ""))
        #expect(!TextNormalizer.containsWord("tuzsuz tereyağı", "tuz"))
        #expect(TextNormalizer.containsWord("tuzsuz tereyağı", "tereyağı"))
        #expect(TextNormalizer.containsWord("domates salçası", "domates salçası"))
    }
}

@Suite("QuantityParser – extra edge cases")
struct QuantityParserExtraTests {
    @Test("Decimal comma with a separate unit word")
    func decimalComma() {
        #expect(QuantityParser.parse("2,5 L süt") == ParsedItem(name: "süt", quantity: 2.5, unit: .litre))
    }

    @Test("Inline unit suffix")
    func inlineSuffix() {
        #expect(QuantityParser.parse("500gr kıyma") == ParsedItem(name: "kıyma", quantity: 500, unit: .gram))
    }

    @Test("A bare number means pieces")
    func barePieces() {
        #expect(QuantityParser.parse("3 yumurta") == ParsedItem(name: "yumurta", quantity: 3, unit: .adet))
    }

    @Test("Packs and bunches")
    func packsAndBunches() {
        #expect(QuantityParser.parse("2 paket makarna") == ParsedItem(name: "makarna", quantity: 2, unit: .paket))
        #expect(QuantityParser.parse("1 demet maydanoz") == ParsedItem(name: "maydanoz", quantity: 1, unit: .demet))
    }

    @Test("Thousands grouping only applies to grams and millilitres")
    func thousandsOnlyForMetric() {
        #expect(QuantityParser.parse("1.000 adet yumurta") == ParsedItem(name: "yumurta", quantity: 1, unit: .adet))
        #expect(QuantityParser.parse("1.5 kg un") == ParsedItem(name: "un", quantity: 1.5, unit: .kilogram))
    }

    @Test("Large metric amounts move to the bigger unit, small ones stay")
    func canonicalization() {
        #expect(QuantityParser.parse("2500 ml su") == ParsedItem(name: "su", quantity: 2.5, unit: .litre))
        #expect(QuantityParser.parse("999 g şeker") == ParsedItem(name: "şeker", quantity: 999, unit: .gram))
    }

    @Test("Unknown unit suffixes are never turned into a quantity")
    func unknownSuffixIsName() {
        let parsed = QuantityParser.parse("2x süt")
        #expect(parsed?.name == "süt")
        #expect(parsed?.quantity == nil)
        #expect(parsed?.unit == nil)
    }

    @Test("Text without a name is rejected")
    func noName() {
        #expect(QuantityParser.parse("") == nil)
        #expect(QuantityParser.parse("12 adet") == nil)
        #expect(QuantityParser.parse(" , ; ") == nil)
    }

    @Test("thousandsValue accepts only 3-digit groups")
    func thousandsValue() {
        #expect(QuantityParser.thousandsValue("1.000") == 1000)
        #expect(QuantityParser.thousandsValue("12.500") == 12500)
        #expect(QuantityParser.thousandsValue("1.5") == nil)
        #expect(QuantityParser.thousandsValue("1000") == nil)
        #expect(QuantityParser.thousandsValue("1234.000") == nil)
    }
}

@Suite("QuantityFormatter – rounding")
struct QuantityFormatterExtraTests {
    @Test("Floating-point noise rounds to a whole number")
    func noise() {
        #expect(QuantityFormatter.format(0.9999999, .litre) == "1 L")
    }

    @Test("Two decimals with a Turkish decimal comma")
    func twoDecimals() {
        #expect(QuantityFormatter.format(1.25, .kilogram) == "1,25 kg")
        #expect(QuantityFormatter.format(0.333, .litre) == "0,33 L")
        #expect(QuantityFormatter.format(-1.5, nil) == "-1,5")
    }

    @Test("Whole numbers and kitchen units")
    func wholeNumbers() {
        #expect(QuantityFormatter.format(250, .gram) == "250 g")
        #expect(QuantityFormatter.format(0, .adet) == "0 adet")
        #expect(QuantityFormatter.format(2, .yemekKasigi) == "2 yemek kaşığı")
    }
}

@Suite("IngredientMatcher – families")
struct IngredientMatcherExtraTests {
    @Test(
        "Generic and specific names match both ways",
        arguments: [("mercimek", "kırmızı mercimek"), ("kırmızı mercimek", "mercimek"),
                    ("sivri biber", "biber"), ("tavuk göğsü", "tavuk"), ("tavuk but", "tavuk"),
                    ("elma sirkesi", "sirke"), ("kuzu eti", "et"), ("Süt", "süt"),
                    ("tam yağlı süt", "süt")]
    )
    func matches(pantry: String, recipe: String) {
        #expect(IngredientMatcher.matches(pantry: pantry, recipe: recipe))
    }

    @Test(
        "Distinct foods and sibling varieties never match",
        arguments: [("yeşil mercimek", "kırmızı mercimek"), ("pul biber", "biber"), ("taze soğan", "soğan"),
                    ("pirinç unu", "un"), ("tavuk suyu", "tavuk"), ("domates", "patates"), ("", "süt")]
    )
    func doesNotMatch(pantry: String, recipe: String) {
        #expect(!IngredientMatcher.matches(pantry: pantry, recipe: recipe))
    }
}

@Suite("TextSearch – folding")
struct TextSearchExtraTests {
    @Test("Turkish letters fold to ASCII after Turkish lowercasing")
    func fold() {
        #expect(TextSearch.fold("ÇİĞ KÖFTE") == "cig kofte")
        #expect(TextSearch.fold("Işık") == "isik")
        #expect(TextSearch.fold("  Şakşuka  ") == "saksuka")
    }

    @Test("Blank queries match everything; others are substring matches")
    func matches() {
        #expect(TextSearch.matches("Mantı", query: ""))
        #expect(TextSearch.matches("Mantı", query: "   "))
        #expect(TextSearch.matches("Kuru Fasulye", query: "FASULYE"))
        #expect(TextSearch.matches("Şakşuka", query: "saksuka"))
        #expect(!TextSearch.matches("Menemen", query: "mercimek"))
    }
}

@Suite("TurkishCollation – ordering")
struct TurkishCollationExtraTests {
    private func sorted(_ words: [String]) -> [String] {
        words.sorted(by: TurkishCollation.areInIncreasingOrder)
    }

    @Test("Turkish letters sort after their Latin partners")
    func alphabet() {
        #expect(sorted(["dolma", "çorba", "cacık"]) == ["cacık", "çorba", "dolma"])
        #expect(sorted(["tavuk", "şeftali", "sucuk"]) == ["sucuk", "şeftali", "tavuk"])
        #expect(sorted(["pasta", "ömer", "ozan"]) == ["ozan", "ömer", "pasta"])
        #expect(sorted(["incir", "ıspanak", "ırmik"]) == ["ırmik", "ıspanak", "incir"])
    }

    @Test("Prefixes, spaces and digits come first")
    func shortAndSpecial() {
        #expect(TurkishCollation.compare("su", "sucuk") == .orderedAscending)
        #expect(TurkishCollation.compare("su böreği", "sucuk") == .orderedAscending)
        #expect(TurkishCollation.compare("10 dakika", "ayran") == .orderedAscending)
        #expect(TurkishCollation.compare("sucuk", "su") == .orderedDescending)
    }

    @Test("Case-insensitive keys, deterministic ties")
    func ties() {
        #expect(TurkishCollation.compare("elma", "elma") == .orderedSame)
        #expect(TurkishCollation.sortKey("Elma") == TurkishCollation.sortKey("elma"))
        #expect(TurkishCollation.compare("Elma", "elma") != .orderedSame)
        #expect(TurkishCollation.sortKey("kâse") == TurkishCollation.sortKey("kase"))
    }
}

@Suite("TextNormalizer – pantry spellings of staples")
struct StapleAliasTests {
    @Test("Black pepper spellings map to karabiber, not to biber", arguments: ["kara biber", "Siyah biber", "toz karabiber", "Çekilmiş karabiber"])
    func blackPepper(_ name: String) {
        #expect(TextNormalizer.normalizeIngredient(name) == "karabiber")
    }

    @Test("A bare oil name is cooking oil", arguments: ["yağ", "Bitkisel yağ", "ayçiçek yağı"])
    func oil(_ name: String) {
        #expect(TextNormalizer.normalizeIngredient(name) == "sıvı yağ")
    }

    @Test("Black pepper in the pantry satisfies karabiber in a recipe")
    func pepperMatches() {
        #expect(IngredientMatcher.matches(pantry: TextNormalizer.normalizeIngredient("kara biber"), recipe: "karabiber"))
    }
}
