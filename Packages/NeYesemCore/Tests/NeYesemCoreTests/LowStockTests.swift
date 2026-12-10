import Foundation
import Testing
@testable import NeYesemCore

@Suite("Low stock")
struct LowStockTests {
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    private func stock(_ name: String, _ quantity: Double?, _ unit: MeasureUnit?) -> InventoryItem {
        InventoryItem(
            normalizedName: TextNormalizer.normalizeIngredient(name),
            displayName: TextNormalizer.capitalizedTurkish(name),
            quantity: quantity,
            unit: unit,
            category: CategoryGuesser.guess(name),
            source: .manual,
            createdAt: date,
            updatedAt: date
        )
    }

    @Test("Staples under their threshold are suggested, lowest share first")
    func suggestsLowStaples() {
        let inventory = [
            stock("süt", 200, .mililitre),   // 0.2 L of 0.5 → 0.4
            stock("yumurta", 2, .adet),      // 2 of 3 → 0.67
            stock("un", 1, .kilogram),       // plenty
            stock("domates", 1, .adet),      // not a tracked staple
            stock("tuz", 0.05, .kilogram),   // 50 g of 100 → 0.5
        ]
        let low = LowStock.runningLow(in: inventory).map(\.normalizedName)
        #expect(low == ["süt", "tuz", "yumurta"])
    }

    @Test("A single item reads as running low only under its staple threshold")
    func singleItem() {
        #expect(LowStock.isRunningLow(stock("süt", 0.3, .litre)))
        #expect(!LowStock.isRunningLow(stock("süt", 1, .litre)))
        #expect(!LowStock.isRunningLow(stock("domates", 1, .adet)))
        #expect(!LowStock.isRunningLow(stock("süt", nil, nil)))
    }

    @Test("Unknown or incomparable amounts and listed items are left alone")
    func skipsUnknown() {
        let inventory = [
            stock("süt", nil, nil),
            stock("un", 1, .paket),
            stock("yumurta", 1, .adet),
        ]
        #expect(LowStock.runningLow(in: inventory, excluding: ["yumurta"]).isEmpty)
    }
}
