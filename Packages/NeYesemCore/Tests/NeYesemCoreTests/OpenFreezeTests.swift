import Foundation
import Testing
@testable import NeYesemCore

private let shopDay = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00 UTC

private func utc() throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
    return calendar
}

private func stocked(_ name: String, storage: StorageLocation? = nil) -> InventoryItem {
    InventoryItem(
        normalizedName: TextNormalizer.normalizeIngredient(name),
        displayName: TextNormalizer.capitalizedTurkish(name),
        quantity: 1, unit: .adet, category: CategoryGuesser.guess(name), source: .manual,
        createdAt: shopDay, updatedAt: shopDay, storage: storage
    )
}

@Suite("Opening and freezing")
struct OpenFreezeTests {
    @Test("Opened milk keeps three days from today, never longer than its date")
    func openedMilk() throws {
        let calendar = try utc()
        let milk = stocked("süt")
        let opened = try #require(ShelfLife.expiryAfterOpening(milk, now: shopDay, calendar: calendar))
        #expect(ShelfLife.daysLeft(until: opened, now: shopDay, calendar: calendar) == 3)

        let fiveDaysLater = try #require(calendar.date(byAdding: .day, value: 5, to: shopDay))
        let late = try #require(ShelfLife.expiryAfterOpening(milk, now: fiveDaysLater, calendar: calendar))
        let original = try #require(ShelfLife.estimatedExpiry(for: milk, calendar: calendar))
        #expect(late == min(original, late))
        #expect(late <= original)
    }

    @Test("Opening a product whose date does not change returns nil")
    func notAffected() throws {
        #expect(ShelfLife.expiryAfterOpening(stocked("pirinç"), now: shopDay, calendar: try utc()) == nil)
    }

    @Test("Freezing starts the freezer's shelf life from today")
    func freezing() throws {
        let calendar = try utc()
        let mince = stocked("kıyma")
        let frozen = try #require(ShelfLife.expiryAfterFreezing(mince, now: shopDay, calendar: calendar))
        #expect(ShelfLife.daysLeft(until: frozen, now: shopDay, calendar: calendar) == 90)
        #expect(ShelfLife.expiryAfterFreezing(stocked("zzz bilinmeyen"), now: shopDay, calendar: calendar) == nil)
    }
}
