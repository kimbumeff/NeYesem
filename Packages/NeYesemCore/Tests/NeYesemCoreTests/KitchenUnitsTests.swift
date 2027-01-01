import Foundation
import Testing
@testable import NeYesemCore

private func isClose(_ value: Double?, _ expected: Double) -> Bool {
    guard let value else { return false }
    return abs(value - expected) < 1e-6
}

@Suite("KitchenUnits")
struct KitchenUnitsTests {
    @Test("Household measures convert through millilitres")
    func volumeConversions() {
        #expect(isClose(KitchenUnits.convert(1, from: .suBardagi, to: .mililitre), 200))
        #expect(isClose(KitchenUnits.convert(2, from: .yemekKasigi, to: .cayKasigi), 6))
        #expect(isClose(KitchenUnits.convert(1.5, from: .litre, to: .suBardagi), 7.5))
        #expect(isClose(KitchenUnits.convert(1, from: .cayBardagi, to: .tatliKasigi), 10))
    }

    @Test("Metric weights convert")
    func weightConversions() {
        #expect(isClose(KitchenUnits.convert(500, from: .gram, to: .kilogram), 0.5))
        #expect(isClose(KitchenUnits.convert(1.2, from: .kilogram, to: .gram), 1200))
    }

    @Test("Weight ↔ volume uses ingredient density")
    func densityConversions() {
        #expect(isClose(KitchenUnits.convert(1, from: .suBardagi, to: .gram, ingredient: "un"), 110))
        #expect(isClose(KitchenUnits.convert(170, from: .gram, to: .suBardagi, ingredient: "toz şeker"), 1))
        #expect(isClose(KitchenUnits.convert(1, from: .suBardagi, to: .gram, ingredient: "Kırmızı mercimek"), 170))
        #expect(isClose(KitchenUnits.convert(1, from: .litre, to: .kilogram, ingredient: "su"), 1))
    }

    @Test("Incompatible units or unknown density give nil")
    func incompatible() {
        #expect(KitchenUnits.convert(1, from: .adet, to: .gram, ingredient: "yumurta") == nil)
        #expect(KitchenUnits.convert(1, from: .suBardagi, to: .gram) == nil)
        #expect(KitchenUnits.convert(1, from: .suBardagi, to: .gram, ingredient: "zzz bilinmeyen") == nil)
        #expect(KitchenUnits.convert(1, from: .demet, to: .mililitre) == nil)
        #expect(KitchenUnits.convert(3, from: .adet, to: .adet) == 3)
    }

    @Test("Coffee cup has no MeasureUnit but converts by itself")
    func coffeeCup() {
        #expect(KitchenMeasure.kahveFincani.measureUnit == nil)
        #expect(KitchenUnits.millilitres(2, of: .kahveFincani) == 140)
        #expect(KitchenMeasure(unit: .suBardagi) == .suBardagi)
        #expect(KitchenMeasure(unit: .gram) == nil)
    }

    @Test("Formats household measures with metric equivalents")
    func formatting() {
        #expect(KitchenUnits.formatted(1.5, .suBardagi) == "1,5 su bardağı (300 ml)")
        #expect(KitchenUnits.formatted(2, .suBardagi, ingredient: "un") == "2 su bardağı (≈ 220 g)")
        #expect(KitchenUnits.formatted(1, .suBardagi, ingredient: "süt") == "1 su bardağı (200 ml)")
        #expect(KitchenUnits.formatted(6, .suBardagi) == "6 su bardağı (1,2 L)")
        #expect(KitchenUnits.formatted(2, unit: .yemekKasigi) == "2 yemek kaşığı (30 ml)")
        #expect(KitchenUnits.formatted(250, unit: .gram) == "250 g")
    }

    @Test("Density lookup accepts varieties and rejects distinct foods")
    func densityLookup() {
        #expect(KitchenUnits.density(for: "Ayçiçek yağı") == 0.92)
        #expect(KitchenUnits.density(for: "pirinç unu") == nil)
        #expect(KitchenUnits.density(for: "") == nil)
    }
}

@Test("Local conversions require a complete volume question")
func localKitchenQuestion() {
    #expect(KitchenMeasure.localVolume("2 su bardağı kaç ml?") == "400 ml")
    #expect(KitchenMeasure.localVolume("Yemek kaşığı kaç mililitre?") == "15 ml")
    #expect(KitchenMeasure.localVolume("How many ml in 3 teaspoons?") == "≈ 15 ml")
    for unknown in ["-2 su bardağı kaç ml", "1 bardak kaç gram", "1,5 su bardağı kaç ml", "1 su bardağı süt kaç ml", "kaç ml"] {
        #expect(KitchenMeasure.localVolume(unknown) == nil)
    }
}

@Test("Pasted recipe notes require complete sections and preserve steps")
func localRecipeNote() throws {
    let note = "Salata\nMalzemeler:\n2 adet domates\n1 adet salatalık\nYapılışı:\nYıka.\nDoğra."
    let parsed = try #require(ImportedRecipeData.fromNote(note))
    #expect(parsed.steps == ["Yıka.", "Doğra."])
    #expect(parsed.makeRecipe(id: "note").ingredients.count == 2)
    #expect(ImportedRecipeData.fromNote("Soup\r\nIngredients:\r\n1 onion\r\nMethod:\r\nChop onion.")?.title == "Soup")
    for bad in [note + "\nMalzemeler:", note + "\nYapılışı:", "Başlık\nMalzemeler\n2 elma\nYapılışı\n",
                note.replacingOccurrences(of: "2 adet domates", with: "2 adet domates (susamlı)"),
                note + String(repeating: "x", count: 900)] {
        #expect(ImportedRecipeData.fromNote(bad) == nil)
    }
}
