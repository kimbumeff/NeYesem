import Foundation
import Testing
@testable import NeYesemCore

@Suite("SpokenPantryParser")
struct SpokenPantryParserTests {
    private func item(_ name: String, _ quantity: Double?, _ unit: MeasureUnit?) -> SpokenPantryItem {
        SpokenPantryItem(name: name, quantity: quantity, unit: unit, category: CategoryGuesser.guess(name))
    }

    @Test("The headline sentence")
    func headline() {
        let items = SpokenPantryParser.parse("iki kilo domates, bir litre süt ve on yumurta")
        #expect(items == [item("domates", 2, .kilogram), item("süt", 1, .litre), item("yumurta", 10, .adet)])
    }

    @Test("Number words", arguments: [(String, Int)]([
        ("bir", 1), ("dokuz", 9), ("on", 10), ("on iki", 12), ("yirmi beş", 25), ("doksan dokuz", 99),
        ("yüz", 100), ("yüz elli", 150), ("iki yüz elli", 250), ("beş yüz", 500), ("bin", 1000),
        ("bin beş yüz", 1500), ("iki bin", 2000)
    ]))
    func numberWords(text: String, value: Int) {
        let words = text.split(separator: " ").map(String.init)
        let result = SpokenPantryParser.readNumberWords(words, from: 0)
        #expect(result?.value == value)
        #expect(result?.consumed == words.count)
    }

    @Test("A number word cannot follow a smaller one")
    func numberStops() {
        #expect(SpokenPantryParser.readNumberWords(["iki", "üç"], from: 0)?.value == 2)
        #expect(SpokenPantryParser.readNumberWords(["iki", "on"], from: 0)?.value == 2)
        #expect(SpokenPantryParser.readNumberWords(["domates"], from: 0) == nil)
    }

    @Test("Fractions and buçuk", arguments: [(String, SpokenPantryItem)]([
        ("bir buçuk kilo patates", SpokenPantryItem(name: "patates", quantity: 1.5, unit: .kilogram, category: .sebzeMeyve)),
        ("yarım kilo peynir", SpokenPantryItem(name: "peynir", quantity: 0.5, unit: .kilogram, category: .sutUrunleri)),
        ("iki kilo buçuk domates", SpokenPantryItem(name: "domates", quantity: 2.5, unit: .kilogram, category: .sebzeMeyve)),
        ("çeyrek kilo kıyma", SpokenPantryItem(name: "kıyma", quantity: 0.25, unit: .kilogram, category: .etTavuk)),
        ("yarım ekmek", SpokenPantryItem(name: "ekmek", quantity: 0.5, unit: .adet, category: .firin))
    ]))
    func fractions(text: String, expected: SpokenPantryItem) {
        #expect(SpokenPantryParser.parse(text) == [expected])
    }

    @Test("Units")
    func units() {
        #expect(SpokenPantryParser.parse("beş yüz gram kıyma") == [item("kıyma", 500, .gram)])
        #expect(SpokenPantryParser.parse("bin beş yüz gram un") == [item("un", 1.5, .kilogram)])
        #expect(SpokenPantryParser.parse("iki yüz elli gram tereyağı") == [item("tereyağı", 250, .gram)])
        #expect(SpokenPantryParser.parse("üç paket makarna") == [item("makarna", 3, .paket)])
        #expect(SpokenPantryParser.parse("bir demet maydanoz") == [item("maydanoz", 1, .demet)])
        #expect(SpokenPantryParser.parse("bir düzine yumurta") == [item("yumurta", 12, .adet)])
        #expect(SpokenPantryParser.parse("on tane yumurta") == [item("yumurta", 10, .adet)])
        #expect(SpokenPantryParser.parse("kilo domates") == [item("domates", 1, .kilogram)])
        #expect(SpokenPantryParser.parse("iki bin mililitre süt") == [item("süt", 2, .litre)])
    }

    @Test("Digits as the recognizer writes them")
    func digits() {
        #expect(SpokenPantryParser.parse("2 kg domates") == [item("domates", 2, .kilogram)])
        #expect(SpokenPantryParser.parse("2kg domates") == [item("domates", 2, .kilogram)])
        #expect(SpokenPantryParser.parse("1,5 litre ayran") == [item("ayran", 1.5, .litre)])
        #expect(SpokenPantryParser.parse("500 gram kıyma, 6 yumurta.") == [item("kıyma", 500, .gram), item("yumurta", 6, .adet)])
    }

    @Test("Separators: ve, ile, commas, a new amount, bir de")
    func separators() {
        #expect(SpokenPantryParser.parse("ekmek ve peynir") == [item("ekmek", nil, nil), item("peynir", nil, nil)])
        #expect(SpokenPantryParser.parse("iki domates üç biber") == [item("domates", 2, .adet), item("biber", 3, .adet)])
        #expect(SpokenPantryParser.parse("süt ile yoğurt") == [item("süt", nil, nil), item("yoğurt", nil, nil)])
        #expect(SpokenPantryParser.parse("iki kilo domates bir de zeytin") == [item("domates", 2, .kilogram), item("zeytin", nil, nil)])
        #expect(SpokenPantryParser.parse("bi kilo elma") == [item("elma", 1, .kilogram)])
    }

    @Test("Amount after the product")
    func amountAfterName() {
        #expect(SpokenPantryParser.parse("domates iki kilo, süt bir litre") == [item("domates", 2, .kilogram), item("süt", 1, .litre)])
        #expect(SpokenPantryParser.parse("yumurta on") == [item("yumurta", 10, .adet)])
    }

    @Test("Multi-word products and normalization")
    func names() {
        #expect(SpokenPantryParser.parse("bir paket kırmızı mercimek") == [item("kırmızı mercimek", 1, .paket)])
        #expect(SpokenPantryParser.parse("bir litre ayçiçek yağı") == [item("sıvı yağ", 1, .litre)])
        #expect(SpokenPantryParser.parse("Dört Sivri Biber") == [item("sivri biber", 4, .adet)])
    }

    @Test("Same product twice is summed")
    func merging() {
        #expect(SpokenPantryParser.parse("bir litre süt ve bir litre süt") == [item("süt", 2, .litre)])
        #expect(SpokenPantryParser.parse("bir kilo domates, iki domates").count == 2)
    }

    @Test("Fillers and empty input")
    func fillers() {
        #expect(SpokenPantryParser.parse("") == [])
        #expect(SpokenPantryParser.parse("ve, ve") == [])
        #expect(SpokenPantryParser.parse("iki kilo") == [])
        #expect(SpokenPantryParser.parse("lütfen dolaba iki kilo domates ekle") == [item("domates", 2, .kilogram)])
    }
}
