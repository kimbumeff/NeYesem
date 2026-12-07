import Foundation
import Testing
@testable import NeYesemCore

@Suite("StarterPack")
struct StarterPackTests {
    @Test("Every staple has a unique name and a positive amount")
    func itemsAreValid() {
        let items = StarterPack.items
        #expect(items.count >= 12)
        #expect(Set(items.map(\.name)).count == items.count)
        #expect(items.allSatisfy { $0.quantity > 0 && $0.quantity.isFinite })
        #expect(items.allSatisfy { !$0.displayName.isEmpty && !$0.amountText.isEmpty })
    }

    @Test("Amounts follow default portions, with realistic overrides", arguments: [(String, Double, MeasureUnit)]([
        ("süt", 1, .litre), ("sıvı yağ", 1, .litre), ("makarna", 500, .gram), ("pirinç", 1, .kilogram),
        ("soğan", 1, .kilogram), ("tuz", 1, .paket), ("yumurta", 10, .adet), ("domates", 4, .adet)
    ]))
    func amounts(name: String, quantity: Double, unit: MeasureUnit) throws {
        let item = try #require(StarterPack.items.first { $0.name == name })
        #expect(item.quantity == quantity)
        #expect(item.unit == unit)
    }

    @Test("Categories are guessed from the name")
    func categories() {
        #expect(StarterPack.item(for: "domates").category == .sebzeMeyve)
        #expect(StarterPack.item(for: "süt").category == .sutUrunleri)
        #expect(StarterPack.item(for: "makarna").category == .kuruGida)
    }

    @Test("Suggested staples are part of the pack")
    func suggestions() {
        let names = Set(StarterPack.items.map(\.name))
        #expect(!StarterPack.suggestedNames.isEmpty)
        #expect(StarterPack.suggestedNames.isSubset(of: names))
    }

    @Test("Picked items come back in display order, unknown names ignored")
    func selection() {
        let picked = StarterPack.items(named: ["pirinç", "tuz", "yok böyle bir şey"])
        #expect(picked.map(\.name) == ["tuz", "pirinç"])
        #expect(StarterPack.items(named: []).isEmpty)
    }

    @Test("Display text is Turkish-capitalized with a formatted amount")
    func displayText() {
        let item = StarterPack.item(for: "yumurta")
        #expect(item.displayName == "Yumurta")
        #expect(item.amountText == "10 adet")
        #expect(item.id == "yumurta")
    }
}
