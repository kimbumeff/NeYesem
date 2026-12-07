import Foundation
import Testing
@testable import NeYesemCore

@Suite("IngredientLineParser")
struct IngredientLineParserTests {
    @Test("Turkish kitchen units", arguments: [(String, String, Double, MeasureUnit)]([
        ("2 su bardağı un", "un", 2.0, MeasureUnit.suBardagi),
        ("1 tatlı kaşığı tuz", "tuz", 1.0, MeasureUnit.tatliKasigi),
        ("200 g tereyağı", "tereyağı", 200.0, MeasureUnit.gram),
        ("200g tereyağı", "tereyağı", 200.0, MeasureUnit.gram),
        ("200 gr. tereyağı", "tereyağı", 200.0, MeasureUnit.gram),
        ("1,5 kg kıyma", "kıyma", 1.5, MeasureUnit.kilogram),
        ("2 yemek kaşığı domates salçası", "domates salçası", 2.0, MeasureUnit.yemekKasigi),
        ("1 çay kaşığı karabiber", "karabiber", 1.0, MeasureUnit.cayKasigi),
        ("3 diş sarımsak", "sarımsak", 3.0, MeasureUnit.dis),
        ("1 paket kabartma tozu", "kabartma tozu", 1.0, MeasureUnit.paket),
        ("500 ml süt", "süt", 500.0, MeasureUnit.mililitre),
        ("1 tepeleme yemek kaşığı un", "un", 1.0, MeasureUnit.yemekKasigi),
        ("1 demet maydanoz", "maydanoz", 1.0, MeasureUnit.demet)
    ]))
    func units(line: String, name: String, quantity: Double, unit: MeasureUnit) throws {
        let ingredient = try #require(IngredientLineParser.parse(line))
        #expect(ingredient.name == name)
        #expect(ingredient.quantity == quantity)
        #expect(ingredient.unit == unit)
        #expect(!ingredient.isOptional)
    }

    @Test("Fractions, ranges and Turkish number words")
    func fractions() throws {
        let half = try #require(IngredientLineParser.parse("½ çay bardağı zeytinyağı"))
        #expect(half.quantity == 0.5)
        #expect(half.unit == .cayBardagi)
        #expect(half.name == "zeytinyağı")

        let mixed = try #require(IngredientLineParser.parse("1 1/2 su bardağı süt"))
        #expect(mixed.quantity == 1.5)
        #expect(mixed.unit == .suBardagi)

        let glued = try #require(IngredientLineParser.parse("1½ su bardağı şeker"))
        #expect(glued.quantity == 1.5)

        let words = try #require(IngredientLineParser.parse("Bir buçuk su bardağı su"))
        #expect(words.quantity == 1.5)
        #expect(words.unit == .suBardagi)
        #expect(words.name == "su")

        let lemon = try #require(IngredientLineParser.parse("Yarım limon"))
        #expect(lemon.quantity == 0.5)
        #expect(lemon.unit == .adet)
        #expect(lemon.name == "limon")

        let range = try #require(IngredientLineParser.parse("2-3 adet yumurta"))
        #expect(range.quantity == 2)
        #expect(range.unit == .adet)
        #expect(range.name == "yumurta")
    }

    @Test("A bare count becomes 'adet'")
    func bareCount() throws {
        let eggs = try #require(IngredientLineParser.parse("3 yumurta"))
        #expect(eggs.name == "yumurta")
        #expect(eggs.quantity == 3)
        #expect(eggs.unit == .adet)
    }

    @Test("No amount means no quantity and no unit")
    func noAmount() throws {
        let salt = try #require(IngredientLineParser.parse("Tuz"))
        #expect(salt.name == "tuz")
        #expect(salt.quantity == nil)
        #expect(salt.unit == nil)
        #expect(salt.note == nil)
    }

    @Test("Descriptive words stay in note, the head noun is the name")
    func descriptiveName() throws {
        let potatoes = try #require(IngredientLineParser.parse("2 adet orta boy patates"))
        #expect(potatoes.name == "patates")
        #expect(potatoes.note == "orta boy patates")
        #expect(potatoes.quantity == 2)
    }

    @Test("Parentheses and comma notes are dropped; optional markers are kept as a flag")
    func notesAndOptional() throws {
        let tomato = try #require(IngredientLineParser.parse("2 adet domates (rendelenmiş)"))
        #expect(tomato.name == "domates")
        #expect(tomato.quantity == 2)

        let grated = try #require(IngredientLineParser.parse("Domates, rendelenmiş"))
        #expect(grated.name == "domates")

        let pepper = try #require(IngredientLineParser.parse("Karabiber (isteğe bağlı)"))
        #expect(pepper.name == "karabiber")
        #expect(pepper.isOptional)

        let parsley = try #require(IngredientLineParser.parse("Maydanoz isteğe bağlı"))
        #expect(parsley.name == "maydanoz")
        #expect(parsley.isOptional)
    }

    @Test("Amount written after the name")
    func trailingAmount() throws {
        let flour = try #require(IngredientLineParser.parse("Un: 2 su bardağı"))
        #expect(flour.name == "un")
        #expect(flour.quantity == 2)
        #expect(flour.unit == .suBardagi)

        let butter = try #require(IngredientLineParser.parse("Tereyağı 200 g"))
        #expect(butter.name == "tereyağı")
        #expect(butter.quantity == 200)
        #expect(butter.unit == .gram)
    }

    @Test("Bullets and list numbers are ignored")
    func bullets() throws {
        let dash = try #require(IngredientLineParser.parse("- 1 paket kabartma tozu"))
        #expect(dash.name == "kabartma tozu")
        #expect(dash.quantity == 1)

        let dot = try #require(IngredientLineParser.parse("• 2 su bardağı un"))
        #expect(dot.quantity == 2)

        let numbered = try #require(IngredientLineParser.parse("1) 2 su bardağı un"))
        #expect(numbered.quantity == 2)
        #expect(numbered.unit == .suBardagi)
        #expect(numbered.name == "un")
    }

    @Test("Headers and empty lines are skipped", arguments: ["", "   ", "Malzemeler:", "Hamuru için:", "MALZEMELER", "-"])
    func skipped(line: String) {
        #expect(IngredientLineParser.parse(line) == nil)
    }

    @Test("parseLines keeps order and skips headers")
    func lines() {
        let text = """
        Malzemeler:
        2 su bardağı un
        1 tatlı kaşığı tuz

        200 g tereyağı
        """
        let names = IngredientLineParser.parseLines(text).map(\.name)
        #expect(names == ["un", "tuz", "tereyağı"])
    }

    @Test("Number helper")
    func numbers() {
        #expect(IngredientLineParser.number(from: "2") == 2)
        #expect(IngredientLineParser.number(from: "1,5") == 1.5)
        #expect(IngredientLineParser.number(from: "1.5") == 1.5)
        #expect(IngredientLineParser.number(from: "1/4") == 0.25)
        #expect(IngredientLineParser.number(from: "¾") == 0.75)
        #expect(IngredientLineParser.number(from: "2-3") == 2)
        #expect(IngredientLineParser.number(from: "1/0") == nil)
        #expect(IngredientLineParser.number(from: "un") == nil)
        #expect(IngredientLineParser.number(from: "-") == nil)
    }
}
