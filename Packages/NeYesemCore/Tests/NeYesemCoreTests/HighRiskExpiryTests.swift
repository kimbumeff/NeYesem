import Foundation
import Testing
@testable import NeYesemCore

private let stockDate = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00 UTC

private func utc() throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
    return calendar
}

private func item(_ name: String, expiresAt: Date? = nil) -> InventoryItem {
    InventoryItem(
        normalizedName: TextNormalizer.normalizeIngredient(name),
        displayName: TextNormalizer.capitalizedTurkish(name),
        quantity: 1,
        unit: .adet,
        category: CategoryGuesser.guess(name),
        source: .manual,
        createdAt: stockDate,
        updatedAt: stockDate,
        expiresAt: expiresAt
    )
}

@Suite("High-risk products get no guessed date")
struct HighRiskExpiryTests {
    @Test("Chicken, fish and milk are high risk; vegetables are not")
    func classification() {
        #expect(ShelfLife.isHighRisk(item("tavuk göğsü")))
        #expect(ShelfLife.isHighRisk(item("levrek")))
        #expect(ShelfLife.isHighRisk(item("süt")))
        #expect(!ShelfLife.isHighRisk(item("domates")))
        #expect(!ShelfLife.isHighRisk(item("yoğurt")))
    }

    @Test("A stamped estimate on chicken is hidden, the vegetable keeps its estimate")
    func stampedEstimateHidden() throws {
        let calendar = try utc()
        let chicken = ShelfLife.stamped(item("tavuk göğsü"), calendar: calendar)
        #expect(chicken.expiresAt != nil) // still stored, just not shown
        #expect(ShelfLife.displayedExpiry(for: chicken, calendar: calendar) == nil)

        let tomato = ShelfLife.stamped(item("domates"), calendar: calendar)
        #expect(ShelfLife.displayedExpiry(for: tomato, calendar: calendar) == tomato.expiresAt)
    }

    @Test("Milk shows no date even with one stored (restock, open and freeze stamp estimates)")
    func storedDateHidden() throws {
        let calendar = try utc()
        let picked = try #require(calendar.date(byAdding: .day, value: 2, to: stockDate))
        let milk = item("süt", expiresAt: picked)
        #expect(ShelfLife.displayedExpiry(for: milk, calendar: calendar) == nil)
    }

    @Test("Expiring-soon and reminders skip guessed dates on chicken")
    func listsSkipChicken() throws {
        let calendar = try utc()
        let chicken = ShelfLife.stamped(item("tavuk göğsü"), calendar: calendar) // fridge: 2 days
        #expect(ShelfLife.expiringSoon([chicken], now: stockDate, calendar: calendar).isEmpty)
        #expect(ExpiryReminderPlanner(calendar: calendar).plan(inventory: [chicken], now: stockDate).isEmpty)
    }
}
