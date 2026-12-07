import Foundation
import Testing
@testable import NeYesemCore

@Suite("DefaultPortions")
struct DefaultPortionsTests {
    @Test("Everyday vegetables and fruit are counted in pieces", arguments: ["domates", "Salatalık", "sivri biber", "limon", "elma", "kırmızı lahana"])
    func produceIsPieces(name: String) {
        #expect(DefaultPortions.portion(for: name) == DefaultPortion(unit: .adet, step: 1))
    }

    @Test("Herbs and greens come in bunches", arguments: ["maydanoz", "Dereotu", "nane", "roka", "taze soğan", "yeşil soğan", "taze nane"])
    func herbsAreBunches(name: String) {
        #expect(DefaultPortions.portion(for: name) == DefaultPortion(unit: .demet, step: 1))
    }

    @Test("Potatoes and onions are bought by the kilo")
    func potatoesByKilo() {
        #expect(DefaultPortions.portion(for: "patates") == DefaultPortion(unit: .kilogram, step: 1))
        #expect(DefaultPortions.portion(for: "kuru soğan") == DefaultPortion(unit: .kilogram, step: 1))
    }

    @Test("Meat is added half a kilo at a time, including varieties", arguments: ["kıyma", "dana kıyma", "kuşbaşı", "tavuk göğsü", "somon"])
    func meatHalfKilo(name: String) {
        #expect(DefaultPortions.portion(for: name) == DefaultPortion(unit: .kilogram, step: 0.5))
    }

    @Test("Cheese and butter use 250 g steps")
    func cheeseGrams() {
        #expect(DefaultPortions.portion(for: "beyaz peynir") == DefaultPortion(unit: .gram, step: 250))
        #expect(DefaultPortions.portion(for: "Kaşar") == DefaultPortion(unit: .gram, step: 250))
        #expect(DefaultPortions.portion(for: "tereyağı") == DefaultPortion(unit: .gram, step: 250))
    }

    @Test("Milk and oil are litres, brand words do not matter")
    func litres() {
        #expect(DefaultPortions.portion(for: "süt") == DefaultPortion(unit: .litre, step: 1))
        #expect(DefaultPortions.portion(for: "Pınar Süt") == DefaultPortion(unit: .litre, step: 1))
        #expect(DefaultPortions.portion(for: "ayran") == DefaultPortion(unit: .litre, step: 1))
        #expect(DefaultPortions.portion(for: "sıvı yağ") == DefaultPortion(unit: .litre, step: 1))
        #expect(DefaultPortions.portion(for: "zeytinyağı") == DefaultPortion(unit: .litre, step: 1))
    }

    @Test("Eggs are pieces, yoghurt half a kilo")
    func eggsAndYoghurt() {
        #expect(DefaultPortions.portion(for: "yumurta") == DefaultPortion(unit: .adet, step: 1))
        #expect(DefaultPortions.portion(for: "yoğurt") == DefaultPortion(unit: .kilogram, step: 0.5))
    }

    @Test("Dry goods by the kilo, pasta by 500 g, spices by the pack")
    func dryGoods() {
        for name in ["un", "şeker", "pirinç", "bulgur", "kırmızı mercimek", "yeşil mercimek", "nohut"] {
            #expect(DefaultPortions.portion(for: name) == DefaultPortion(unit: .kilogram, step: 1), "\(name)")
        }
        #expect(DefaultPortions.portion(for: "makarna") == DefaultPortion(unit: .gram, step: 500))
        #expect(DefaultPortions.portion(for: "pul biber") == DefaultPortion(unit: .paket, step: 1))
        #expect(DefaultPortions.portion(for: "tuz") == DefaultPortion(unit: .paket, step: 1))
    }

    @Test("The most specific name wins over a shorter one inside it")
    func specificBeatsGeneric() {
        #expect(DefaultPortions.portion(for: "domates salçası") == DefaultPortion(unit: .adet, step: 1))
        #expect(DefaultPortions.portion(for: "ton balığı") == DefaultPortion(unit: .adet, step: 1))
        #expect(DefaultPortions.portion(for: "taze fasulye") == DefaultPortion(unit: .kilogram, step: 0.5))
    }

    @Test("Unknown products fall back to their category, then to one piece")
    func categoryFallback() {
        #expect(DefaultPortions.portion(for: "kinoa", category: .kuruGida) == DefaultPortion(unit: .kilogram, step: 1))
        #expect(DefaultPortions.portion(for: "enerji içeceği", category: .icecek) == DefaultPortion(unit: .litre, step: 1))
        #expect(DefaultPortions.portion(for: "bilinmeyen şey") == DefaultPortion(unit: .adet, step: 1))
    }

    @Test("Every unit used is one a user can pick for the pantry")
    func onlyPantryUnits() {
        let units = Set(DefaultPortions.table.values.map(\.unit))
            .union(FoodCategory.allCases.map { DefaultPortions.portion(for: $0).unit })
        #expect(units.isSubset(of: Set(MeasureUnit.pantryUnits)))
        #expect(DefaultPortions.table.values.allSatisfy { $0.step > 0 })
    }

    @Test("Existing pantry unit is kept: compatible steps are converted")
    func stepInExistingUnit() {
        #expect(DefaultPortions.step(for: "kıyma", category: nil, unit: .gram) == DefaultPortion(unit: .gram, step: 500))
        #expect(DefaultPortions.step(for: "süt", category: nil, unit: .mililitre) == DefaultPortion(unit: .mililitre, step: 1000))
        #expect(DefaultPortions.step(for: "tereyağı", category: nil, unit: .gram) == DefaultPortion(unit: .gram, step: 250))
    }

    @Test("Incompatible pantry unit gets a natural step of its own")
    func stepInIncompatibleUnit() {
        #expect(DefaultPortions.step(for: "domates", category: nil, unit: .gram) == DefaultPortion(unit: .gram, step: 100))
        #expect(DefaultPortions.step(for: "domates", category: nil, unit: .kilogram) == DefaultPortion(unit: .kilogram, step: 0.5))
        #expect(DefaultPortions.step(for: "makarna", category: nil, unit: .paket) == DefaultPortion(unit: .paket, step: 1))
        #expect(DefaultPortions.step(for: "yumurta", category: nil, unit: nil) == DefaultPortion(unit: .adet, step: 1))
    }

    @Test("Applying a step never goes below zero and drops float noise")
    func applying() {
        #expect(DefaultPortions.applying(-0.5, to: 0.5) == 0)
        #expect(DefaultPortions.applying(-1, to: 0.5) == 0)
        #expect(DefaultPortions.applying(0.1, to: 0.2) == 0.3)
        #expect(DefaultPortions.applying(250, to: 250) == 500)
    }

    @Test("Step text reads naturally")
    func stepText() {
        #expect(DefaultPortion(unit: .kilogram, step: 0.5).stepText == "0,5 kg")
        #expect(DefaultPortion(unit: .adet, step: 1).stepText == "1 adet")
        #expect(DefaultPortion(unit: .gram, step: 250).stepText == "250 g")
    }
}
