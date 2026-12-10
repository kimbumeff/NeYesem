import Foundation
import Testing
@testable import NeYesemCore

private let shelfStart = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00 UTC

private func utcCalendar() throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
    return calendar
}

private func daysAfter(_ days: Int, _ date: Date, _ calendar: Calendar) throws -> Date {
    try #require(calendar.date(byAdding: .day, value: days, to: date))
}

@Suite("ShelfLife")
struct ShelfLifeTests {
    @Test("Common groceries get their table estimate", arguments: [(String, Int)]([
        ("süt", 6), ("Pınar Süt", 6), ("yoğurt", 10), ("kıyma", 2), ("tavuk", 2), ("tavuk göğsü", 2),
        ("balık", 1), ("ekmek", 3), ("domates", 7), ("marul", 5), ("maydanoz", 5), ("muz", 5),
        ("elma", 30), ("patates", 30), ("soğan", 30), ("beyaz peynir", 21), ("yumurta", 28), ("kaşar", 30)
    ]))
    func tableDays(name: String, days: Int) {
        #expect(ShelfLife.days(for: name) == days)
    }

    @Test("Usual storage: perishables in the fridge, staples in the cupboard")
    func defaultStorage() {
        #expect(ShelfLife.defaultStorage(for: "süt") == .buzdolabi)
        #expect(ShelfLife.defaultStorage(for: "patates") == .dolap)
        #expect(ShelfLife.defaultStorage(for: "pirinç") == .dolap)
        #expect(ShelfLife.defaultStorage(for: "zzz bilinmeyen") == nil)
    }

    @Test("Storage changes the estimate")
    func storageChanges() {
        #expect(ShelfLife.days(for: "kıyma", storage: .dondurucu) == 90)
        #expect(ShelfLife.days(for: "süt", storage: .dolap) == 2)
        // Raw meat, poultry and fish left out: today only, never "1 more day".
        #expect(ShelfLife.days(for: "kıyma", storage: .dolap) == 0)
        #expect(ShelfLife.days(for: "tavuk", storage: .dolap) == 0)
        #expect(ShelfLife.days(for: "balık", storage: .dolap) == 0)
        #expect(ShelfLife.days(for: "kıyma", storage: .buzdolabi) == 2)
        #expect(ShelfLife.days(for: "pirinç", storage: .buzdolabi) == 365)
        #expect(ShelfLife.days(for: "pirinç", storage: .dondurucu) == 365)
        #expect(ShelfLife.days(for: "domates", storage: .dondurucu) == ShelfLife.defaultFreezerDays)
    }

    @Test("Unknown products fall back to their category, or nil")
    func fallbacks() {
        #expect(ShelfLife.days(for: "zzz", category: .sebzeMeyve) == 7)
        #expect(ShelfLife.days(for: "zzz", category: .etTavuk) == 2)
        #expect(ShelfLife.days(for: "zzz bilinmeyen") == nil)
        #expect(ShelfLife.days(for: "") == nil)
        #expect(ShelfLife.days(for: "elma sirkesi") == 365) // a vinegar, not an apple
    }

    @Test("Dried spices are shelf-stable, not fresh peppers or fresh mint", arguments: [
        "pul biber", "toz biber", "kuru nane", "karabiber", "kimyon", "kekik", "sumak", "tarçın"
    ])
    func driedSpices(name: String) {
        #expect(ShelfLife.defaultStorage(for: name) == .dolap)
        #expect(ShelfLife.days(for: name) == 730)
    }

    @Test("Recipe staples added to the table", arguments: [(String, Int)]([
        ("ceviz", 180), ("maya", 365), ("kabartma tozu", 365), ("erişte", 365), ("bezelye", 3),
        ("mısır", 3), ("pancar", 21), ("zencefil", 21), ("kereviz", 14), ("nar", 30), ("uskumru", 1),
        ("taze barbunya", 4), ("barbunya", 365)
    ]))
    func addedStaples(name: String, days: Int) {
        #expect(ShelfLife.days(for: name) == days)
    }

    @Test("A pantry item named Kuru Nane keeps like a dried herb, not fresh mint")
    func driedMintItem() {
        let item = InventoryItem(
            normalizedName: TextNormalizer.normalizeIngredient("kuru nane"), displayName: "Kuru Nane",
            quantity: 1, unit: .paket, category: .temelMalzemeler, source: .manual,
            createdAt: shelfStart, updatedAt: shelfStart
        )
        #expect(ShelfLife.stamped(item).storage == .dolap)
        #expect(ShelfLife.days(for: item.displayName) == 730)
    }

    @Test("Fresh pulses and corn keep for months once frozen")
    func frozenPulses() {
        #expect(ShelfLife.days(for: "bezelye", storage: .dondurucu) == 240)
        #expect(ShelfLife.days(for: "ceviz", storage: .dondurucu) == 365)
    }

    @Test("Expiry is the added date plus the shelf life")
    func expiry() throws {
        let calendar = try utcCalendar()
        let expiry = ShelfLife.estimatedExpiry(for: "süt", addedAt: shelfStart, calendar: calendar)
        let sixDaysLater = try daysAfter(6, shelfStart, calendar)
        #expect(expiry == sixDaysLater)
        #expect(ShelfLife.estimatedExpiry(for: "zzz bilinmeyen", addedAt: shelfStart, calendar: calendar) == nil)
    }

    @Test("Freshness by calendar days left")
    func freshnessStates() throws {
        let calendar = try utcCalendar()
        let now = shelfStart
        let expected: [(Int, Freshness)] = [(5, .taze), (3, .taze), (2, .yakinda), (1, .yakinda), (0, .bugun), (-1, .gecti)]
        for (days, freshness) in expected {
            let expiry = try daysAfter(days, now, calendar)
            #expect(ShelfLife.freshness(expiry: expiry, now: now, calendar: calendar) == freshness)
        }
        let laterToday = now.addingTimeInterval(3 * 3600)
        #expect(ShelfLife.freshness(expiry: laterToday, now: now, calendar: calendar) == .bugun)
    }

    @Test("Pantry items count from when they were stocked")
    func itemFreshness() throws {
        let calendar = try utcCalendar()
        let milk = InventoryItem(
            normalizedName: "süt", displayName: "Süt", quantity: 1, unit: .litre,
            category: .sutUrunleri, source: .manual, createdAt: shelfStart, updatedAt: shelfStart
        )
        let expected: [(Int, Freshness)] = [(0, .taze), (5, .yakinda), (6, .bugun), (8, .gecti)]
        for (days, freshness) in expected {
            let now = try daysAfter(days, shelfStart, calendar)
            #expect(ShelfLife.freshness(of: milk, now: now, calendar: calendar) == freshness)
        }
        let eightDaysLater = try daysAfter(8, shelfStart, calendar)
        let frozen = ShelfLife.freshness(of: milk, now: eightDaysLater, storage: .dondurucu, calendar: calendar)
        #expect(frozen == .taze)
    }
}
