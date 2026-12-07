import Foundation
import Testing
@testable import NeYesemCore

@Suite("TextNormalizer")
struct TextNormalizerTests {
    @Test("Turkish dotted/dotless I is lowercased correctly")
    func turkishLowercase() {
        #expect(TextNormalizer.normalize("IZGARA İNCİR") == "ızgara incir")
    }

    @Test("Whitespace is trimmed and collapsed")
    func whitespace() {
        #expect(TextNormalizer.normalize("  Kırmızı   Mercimek \n") == "kırmızı mercimek")
    }

    @Test("Known aliases map to canonical ingredient names", arguments: [(String, String)]([
        ("Kuru Soğan", "soğan"),
        ("Yumurtalar", "yumurta"),
        ("Zeytin Yağı", "zeytinyağı"),
        ("Tere yağı", "tereyağı"),
        ("Salça", "domates salçası"),
        ("Ayçiçek Yağı", "sıvı yağ")
    ]))
    func aliases(input: String, expected: String) {
        #expect(TextNormalizer.normalizeIngredient(input) == expected)
    }

    @Test("Turkish capitalization uses dotted capital İ")
    func capitalize() {
        #expect(TextNormalizer.capitalizedTurkish("incir") == "İncir")
        #expect(TextNormalizer.capitalizedTurkish("ıspanak") == "Ispanak")
        #expect(TextNormalizer.capitalizedTurkish("") == "")
    }

    @Test("Whole-word containment does not match inside other words")
    func wholeWord() {
        #expect(TextNormalizer.containsWord("tam buğday unu", "unu"))
        #expect(TextNormalizer.containsWord("galeta unu", "galeta unu"))
        #expect(!TextNormalizer.containsWord("tuzsuz tereyağı", "un"))
        #expect(TextNormalizer.containsWord("un", "un"))
    }
}

@Suite("QuantityParser")
struct QuantityParserTests {
    @Test("Spec example: '2L süt' becomes süt, 2 litre")
    func compactLitre() {
        let parsed = QuantityParser.parse("2L süt")
        #expect(parsed == ParsedItem(name: "süt", quantity: 2, unit: .litre))
    }

    @Test("Spec example: '2000 ml süt' becomes süt, 2 litre")
    func millilitresConverted() {
        let parsed = QuantityParser.parse("2000 ml süt")
        #expect(parsed == ParsedItem(name: "süt", quantity: 2, unit: .litre))
    }

    @Test("Trailing quantity is parsed")
    func trailingQuantity() {
        #expect(QuantityParser.parse("Domates 1,5 kg") == ParsedItem(name: "domates", quantity: 1.5, unit: .kilogram))
    }

    @Test("Grams over a kilo convert to kilograms")
    func gramsConverted() {
        #expect(QuantityParser.parse("1500g pirinç") == ParsedItem(name: "pirinç", quantity: 1.5, unit: .kilogram))
    }

    @Test("Bare number means pieces")
    func barePieces() {
        #expect(QuantityParser.parse("6 yumurta") == ParsedItem(name: "yumurta", quantity: 6, unit: .adet))
    }

    @Test("Spec rule: no visible quantity means nil quantity and unit — never invent")
    func noQuantity() {
        #expect(QuantityParser.parse("Yoğurt") == ParsedItem(name: "yoğurt", quantity: nil, unit: nil))
    }

    @Test("Empty input yields nil")
    func empty() {
        #expect(QuantityParser.parse("   ") == nil)
        #expect(QuantityParser.parse("2 kg") == nil)
    }
}

@Suite("QuantityFormatter")
struct QuantityFormatterTests {
    @Test("Formats with Turkish decimal comma and unit")
    func formats() {
        #expect(QuantityFormatter.format(1.5, .kilogram) == "1,5 kg")
        #expect(QuantityFormatter.format(2, .litre) == "2 L")
        #expect(QuantityFormatter.format(3, .adet) == "3 adet")
        #expect(QuantityFormatter.format(nil, nil) == nil)
        #expect(QuantityFormatter.format(nil, .suBardagi) == nil)
        #expect(QuantityFormatter.format(2, nil) == "2")
    }
}

@Suite("CategoryGuesser")
struct CategoryGuesserTests {
    @Test("Common items get sensible categories", arguments: [(String, FoodCategory)]([
        ("tavuk göğsü", FoodCategory.etTavuk),
        ("kıyma", .etTavuk),
        ("domates", .sebzeMeyve),
        ("beyaz peynir", .sutUrunleri),
        ("kırmızı mercimek", .bakliyat),
        ("makarna", .kuruGida),
        ("ton balığı", .balikDeniz),
        ("tuz", .temelMalzemeler),
        ("kayısı", .sebzeMeyve),
        ("bal kabağı", .sebzeMeyve),
        ("karnabahar", .sebzeMeyve),
        ("bal", .kahvaltilik),
        ("tereyağı", .sutUrunleri),
        ("zzz bilinmeyen", .diger)
    ]))
    func guesses(name: String, expected: FoodCategory) {
        #expect(CategoryGuesser.guess(name) == expected)
    }
}
