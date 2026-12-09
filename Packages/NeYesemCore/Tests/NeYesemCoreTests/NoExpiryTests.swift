import Foundation
import Testing
@testable import NeYesemCore

private let stockDate = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00 UTC

private func utc() throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
    return calendar
}

private func sample(
    _ name: String,
    expiresAt: Date? = nil,
    storage: StorageLocation? = nil,
    noExpiry: Bool = false,
    createdAt: Date = stockDate
) -> InventoryItem {
    InventoryItem(
        normalizedName: TextNormalizer.normalizeIngredient(name),
        displayName: TextNormalizer.capitalizedTurkish(name),
        quantity: 1,
        unit: .adet,
        category: CategoryGuesser.guess(name),
        source: .manual,
        createdAt: createdAt,
        updatedAt: createdAt,
        expiresAt: expiresAt,
        storage: storage,
        noExpiry: noExpiry
    )
}

@Suite("Tarih yok (no expiry by choice)")
struct NoExpiryTests {
    @Test("A product marked Tarih yok is never given an estimated date")
    func neverEstimated() throws {
        let calendar = try utc()
        let milk = sample("süt", noExpiry: true)
        #expect(ShelfLife.estimatedExpiry(for: milk, calendar: calendar) == nil)
        #expect(ShelfLife.estimatedExpiry(for: milk, storage: .dondurucu, calendar: calendar) == nil)
        #expect(ShelfLife.freshness(of: milk, now: stockDate, calendar: calendar) == nil)
    }

    @Test("The same product without the choice still gets an estimate")
    func estimatedWithoutChoice() throws {
        let calendar = try utc()
        #expect(ShelfLife.estimatedExpiry(for: sample("süt"), calendar: calendar) != nil)
    }

    @Test("Stamping fills the storage place but no date")
    func stampingKeepsNoDate() throws {
        let calendar = try utc()
        let stamped = ShelfLife.stamped(sample("süt", noExpiry: true), calendar: calendar)
        #expect(stamped.expiresAt == nil)
        #expect(stamped.storage != nil)
        #expect(stamped.noExpiry)
    }

    @Test("A real date always wins over Tarih yok")
    func dateWins() {
        let dated = sample("süt", expiresAt: stockDate, noExpiry: true)
        #expect(!dated.noExpiry)
        let cleared = sample("süt", noExpiry: true).withFreshness(expiresAt: stockDate, storage: nil, at: stockDate)
        #expect(!cleared.noExpiry)
    }

    @Test("Other edits keep the choice")
    func editsKeepChoice() {
        let milk = sample("süt", noExpiry: true)
        #expect(milk.withAmount(2, unit: .adet, at: stockDate).noExpiry)
        #expect(milk.updating(quantity: 3, unit: .adet, at: stockDate).noExpiry)
        #expect(milk.withFreshness(expiresAt: nil, storage: .buzdolabi, at: stockDate).noExpiry)
    }

    @Test("Restocking with a dated portion clears it; two undated portions keep it")
    func restock() throws {
        let calendar = try utc()
        let later = try #require(calendar.date(byAdding: .day, value: 1, to: stockDate))
        let pantry = [ShelfLife.stamped(sample("süt", noExpiry: true), calendar: calendar)]

        let withDated = ShelfLife.adding(sample("süt", createdAt: later), to: pantry, at: later, calendar: calendar)
        #expect(withDated.count == 1)
        #expect(!withDated[0].noExpiry)
        #expect(withDated[0].expiresAt != nil)

        let withUndated = ShelfLife.adding(sample("süt", noExpiry: true, createdAt: later), to: pantry, at: later, calendar: calendar)
        #expect(withUndated.count == 1)
        #expect(withUndated[0].noExpiry)
        #expect(withUndated[0].expiresAt == nil)
    }

    @Test("Coding: written only when set, read back, absent means false")
    func coding() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let marked = sample("süt", noExpiry: true)
        let markedJSON = try #require(String(data: try encoder.encode(marked), encoding: .utf8))
        #expect(markedJSON.contains("noExpiry"))
        #expect(try decoder.decode(InventoryItem.self, from: Data(markedJSON.utf8)).noExpiry)

        let plainJSON = try #require(String(data: try encoder.encode(sample("süt")), encoding: .utf8))
        #expect(!plainJSON.contains("noExpiry"))
        #expect(!(try decoder.decode(InventoryItem.self, from: Data(plainJSON.utf8)).noExpiry))
    }

    @Test("Two devices: the newer copy's Tarih yok wins the merge, and an older one loses")
    func mergeConflict() {
        let id = UUID()
        let later = stockDate.addingTimeInterval(60)
        let dated = InventoryItem(
            id: id, normalizedName: "süt", displayName: "Süt", quantity: 1, unit: .litre,
            category: .sutUrunleri, source: .manual, createdAt: stockDate, updatedAt: stockDate,
            expiresAt: stockDate.addingTimeInterval(86_400 * 6)
        )
        let undatedLater = dated.withFreshness(expiresAt: nil, storage: .buzdolabi, noExpiry: true, at: later)

        let local = KitchenSnapshot(inventory: [undatedLater], shopping: [], preferences: .empty)
        let remote = KitchenSnapshot(inventory: [dated], shopping: [], preferences: .empty)
        #expect(SnapshotMerger.merge(local: local, remote: remote).inventory.first?.noExpiry == true)

        let swapped = SnapshotMerger.merge(
            local: KitchenSnapshot(inventory: [dated], shopping: [], preferences: .empty),
            remote: local
        )
        #expect(swapped.inventory.first?.noExpiry == true)
        #expect(swapped.inventory.first?.expiresAt == nil)
    }
}
