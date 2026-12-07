import Foundation
import Testing
@testable import NeYesemCore

@Suite("PackageQuantityParser")
struct PackageQuantityParserTests {
    @Test("Reads printed package sizes", arguments: [(String, Double, MeasureUnit)]([
        ("1 L", 1, .litre), ("1L", 1, .litre), ("1 lt", 1, .litre), ("1,5 l", 1.5, .litre),
        ("500 g", 500, .gram), ("500gr", 500, .gram), ("500 gr.", 500, .gram), ("1 kg", 1, .kilogram),
        ("1.000 g", 1, .kilogram), ("1000 ml", 1, .litre), ("200 ml", 200, .mililitre),
        ("33 cl", 330, .mililitre), ("0,856 KG", 0.856, .kilogram), ("2 paket", 2, .paket),
        ("12 adet", 12, .adet), ("1 demet", 1, .demet), ("750 g ℮", 750, .gram)
    ]))
    func metricSizes(text: String, quantity: Double, unit: MeasureUnit) {
        #expect(PackageQuantityParser.parse(text) == PackageQuantity(quantity: quantity, unit: unit))
    }

    @Test("Counts written as 10'lu become pieces", arguments: [(String, Double)]([
        ("10'lu", 10), ("30 lu yumurta", 30), ("6’lı", 6), ("15'li", 15), ("4lü", 4)
    ]))
    func countSuffix(text: String, count: Double) {
        #expect(PackageQuantityParser.parse(text) == PackageQuantity(quantity: count, unit: .adet))
    }

    @Test("Multipacks multiply")
    func multipacks() {
        #expect(PackageQuantityParser.parse("6 x 200 ml") == PackageQuantity(quantity: 1.2, unit: .litre))
        #expect(PackageQuantityParser.parse("6x200ml") == PackageQuantity(quantity: 1.2, unit: .litre))
        #expect(PackageQuantityParser.parse("4 × 125 g") == PackageQuantity(quantity: 500, unit: .gram))
        #expect(PackageQuantityParser.parse("200 ml x 6") == PackageQuantity(quantity: 1.2, unit: .litre))
    }

    @Test("Bottles with a count add up, weights stay as printed")
    func countWithSize() {
        #expect(PackageQuantityParser.parse("Su 0,5 L 12'li") == PackageQuantity(quantity: 6, unit: .litre))
        #expect(PackageQuantityParser.parse("Browni 10'lu 400 g") == PackageQuantity(quantity: 400, unit: .gram))
    }

    @Test("No size, no quantity")
    func nothingInvented() {
        #expect(PackageQuantityParser.parse("Pınar Süt") == nil)
        #expect(PackageQuantityParser.parse("") == nil)
        #expect(PackageQuantityParser.parse("0 g") == nil)
        #expect(PackageQuantityParser.parse("Coca Cola Zero") == nil)
    }

    @Test("Split keeps the name words")
    func split() {
        let parsed = PackageQuantityParser.split("Pınar Süt 1L")
        #expect(parsed.name == "pınar süt")
        #expect(parsed.quantity == PackageQuantity(quantity: 1, unit: .litre))

        let eggs = PackageQuantityParser.split("Köy Yumurtası 10'lu")
        #expect(eggs.name == "köy yumurtası")
        #expect(eggs.quantity == PackageQuantity(quantity: 10, unit: .adet))

        let lik = PackageQuantityParser.split("Ayran 1 L'lik")
        #expect(lik.name == "ayran")
    }
}
