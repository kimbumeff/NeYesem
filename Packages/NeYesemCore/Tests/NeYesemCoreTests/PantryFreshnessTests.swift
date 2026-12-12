import Foundation
import Testing
@testable import NeYesemCore

private let stockDate = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00 UTC

private func utc() throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
    return calendar
}

private func day(_ offset: Int, from date: Date = stockDate, _ calendar: Calendar) throws -> Date {
    try #require(calendar.date(byAdding: .day, value: offset, to: date))
}

private func pantryItem(
    _ name: String,
    quantity: Double? = 1,
    unit: MeasureUnit? = .adet,
    createdAt: Date = stockDate,
    expiresAt: Date? = nil,
    storage: StorageLocation? = nil
) -> InventoryItem {
    InventoryItem(
        normalizedName: TextNormalizer.normalizeIngredient(name),
        displayName: TextNormalizer.capitalizedTurkish(name),
        quantity: quantity,
        unit: unit,
        category: CategoryGuesser.guess(name),
        source: .manual,
        createdAt: createdAt,
        updatedAt: createdAt,
        expiresAt: expiresAt,
        storage: storage
    )
}

@Suite("Pantry item freshness fields")
struct InventoryItemFreshnessCodingTests {
    @Test("Items saved before freshness existed still decode")
    func decodesOldJSON() throws {
        let json = """
        {"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","normalizedName":"süt","displayName":"Süt",
         "quantity":1,"unit":"litre","category":"sut_urunleri","source":"manual",
         "createdAt":"2027-01-15T08:00:00Z","updatedAt":"2027-01-15T08:00:00Z"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let item = try decoder.decode(InventoryItem.self, from: Data(json.utf8))
        #expect(item.displayName == "Süt")
        #expect(item.expiresAt == nil)
        #expect(item.storage == nil)
    }

    @Test("An unknown storage place from a newer version is dropped, not fatal")
    func unknownStorage() throws {
        let json = """
        {"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","normalizedName":"süt","displayName":"Süt",
         "category":"sut_urunleri","source":"manual","storage":"kiler",
         "createdAt":"2027-01-15T08:00:00Z","updatedAt":"2027-01-15T08:00:00Z"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let item = try decoder.decode(InventoryItem.self, from: Data(json.utf8))
        #expect(item.storage == nil)
        #expect(item.quantity == nil)
    }

    @Test("Freshness survives a round trip and is omitted when unknown")
    func roundTrip() throws {
        let calendar = try utc()
        let item = pantryItem("süt", expiresAt: try day(6, calendar), storage: .buzdolabi)
        let decoded = try JSONDecoder().decode(InventoryItem.self, from: JSONEncoder().encode(item))
        #expect(decoded == item)

        let plain = pantryItem("tuz", quantity: nil, unit: nil)
        let text = String(decoding: try JSONEncoder().encode(plain), as: UTF8.self)
        #expect(!text.contains("expiresAt"))
        #expect(!text.contains("storage"))
        #expect(!text.contains("quantity"))
    }

    @Test("Editing name or amount keeps the expiry and storage")
    func editsKeepFreshness() throws {
        let calendar = try utc()
        let expiry = try day(6, calendar)
        let item = pantryItem("süt", expiresAt: expiry, storage: .buzdolabi)
        let renamed = item.updating(displayName: "Pınar Süt", quantity: 2, unit: .litre, at: stockDate)
        #expect(renamed.expiresAt == expiry)
        #expect(renamed.storage == .buzdolabi)
        let refilled = item.withAmount(3, unit: .litre, at: stockDate)
        #expect(refilled.expiresAt == expiry)
        #expect(refilled.quantity == 3)
        let cleared = item.withFreshness(expiresAt: nil, storage: .dondurucu, at: stockDate.addingTimeInterval(60))
        #expect(cleared.expiresAt == nil)
        #expect(cleared.storage == .dondurucu)
        #expect(cleared.updatedAt == stockDate.addingTimeInterval(60))
    }
}

@Suite("Pantry freshness helpers")
struct PantryFreshnessTests {
    @Test("Badge copy by days left")
    func badges() {
        #expect(ShelfLife.badgeText(daysLeft: 3) == "3 gün kaldı")
        #expect(ShelfLife.badgeText(daysLeft: 1) == "Yarın")
        #expect(ShelfLife.badgeText(daysLeft: 0) == "Bugün")
        #expect(ShelfLife.badgeText(daysLeft: -2) == "Geçti")
        #expect(ShelfLife.freshness(daysLeft: 3) == .taze)
        #expect(ShelfLife.freshness(daysLeft: 2) == .yakinda)
        #expect(ShelfLife.freshness(daysLeft: 0) == .bugun)
        #expect(ShelfLife.freshness(daysLeft: -1) == .gecti)
    }

    @Test("Stamping fills the usual storage and the estimated expiry, keeps known values")
    func stamping() throws {
        let calendar = try utc()
        let milk = ShelfLife.stamped(pantryItem("süt"), calendar: calendar)
        #expect(milk.storage == .buzdolabi)
        let sixDays = try day(6, calendar)
        #expect(milk.expiresAt == sixDays)
        #expect(milk.updatedAt == stockDate)

        let frozen = ShelfLife.stamped(pantryItem("kıyma", storage: .dondurucu), calendar: calendar)
        let ninetyDays = try day(90, calendar)
        #expect(frozen.expiresAt == ninetyDays)

        let chosen = try day(2, calendar)
        #expect(ShelfLife.stamped(pantryItem("süt", expiresAt: chosen), calendar: calendar).expiresAt == chosen)

        let unknown = ShelfLife.stamped(pantryItem("zzz bilinmeyen"), calendar: calendar)
        #expect(unknown.expiresAt == nil)
    }

    @Test("An item's own expiry wins over the estimate")
    func ownExpiryWins() throws {
        let calendar = try utc()
        let chosen = try day(1, calendar)
        let milk = pantryItem("süt", expiresAt: chosen)
        #expect(ShelfLife.estimatedExpiry(for: milk, calendar: calendar) == chosen)
        #expect(ShelfLife.freshness(of: milk, now: stockDate, calendar: calendar) == .yakinda)
    }

    @Test("Adding a new product estimates its expiry")
    func addingNew() throws {
        let calendar = try utc()
        let result = ShelfLife.adding(pantryItem("yoğurt"), to: [], at: stockDate, calendar: calendar)
        #expect(result.count == 1)
        let tenDays = try day(10, calendar)
        #expect(result.first?.expiresAt == tenDays)
        #expect(result.first?.storage == .buzdolabi)
    }

    @Test("A restock keeps the earlier expiry and the existing storage")
    func restockKeepsEarlier() throws {
        let calendar = try utc()
        let oldExpiry = try day(2, calendar)
        let existing = pantryItem("süt", quantity: 1, unit: .litre, expiresAt: oldExpiry, storage: .buzdolabi)
        let restockDate = try day(1, calendar)
        let more = pantryItem("süt", quantity: 1, unit: .litre, createdAt: restockDate)
        let result = ShelfLife.adding(more, to: [existing], at: restockDate, calendar: calendar)
        #expect(result.count == 1)
        #expect(result.first?.id == existing.id)
        #expect(result.first?.quantity == 2)
        #expect(result.first?.expiresAt == oldExpiry)
        #expect(result.first?.storage == .buzdolabi)
    }

    @Test("A restock replaces an expiry that already passed")
    func restockReplacesPassed() throws {
        let calendar = try utc()
        let existing = pantryItem("süt", quantity: 1, unit: .litre, expiresAt: try day(-3, calendar))
        let restockDate = try day(0, calendar)
        let result = ShelfLife.adding(pantryItem("süt", quantity: 1, unit: .litre), to: [existing], at: restockDate, calendar: calendar)
        let sixDays = try day(6, calendar)
        #expect(result.first?.expiresAt == sixDays)
    }

    @Test("Expiring soon: within two days, passed included, soonest first")
    func expiringSoon() throws {
        let calendar = try utc()
        let items = [
            pantryItem("domates", expiresAt: try day(2, calendar)),
            pantryItem("lor", expiresAt: try day(-1, calendar)),
            pantryItem("pirinç", expiresAt: try day(200, calendar)),
            pantryItem("yoğurt", expiresAt: try day(0, calendar)),
            pantryItem("zzz bilinmeyen")
        ]
        let soon = ShelfLife.expiringSoon(items, now: stockDate, calendar: calendar).map(\.normalizedName)
        #expect(soon == ["lor", "yoğurt", "domates"])
    }
}

@Suite("Expiry reminders")
struct ExpiryReminderPlannerTests {
    @Test("One notification per day at 09:00 the day before, naming every item")
    func groupsByDay() throws {
        let calendar = try utc()
        let items = [
            pantryItem("lor", expiresAt: try day(3, calendar)),
            pantryItem("yoğurt", expiresAt: try day(3, calendar).addingTimeInterval(5 * 3600)),
            pantryItem("domates", expiresAt: try day(5, calendar))
        ]
        let plan = ExpiryReminderPlanner(calendar: calendar).plan(inventory: items, now: stockDate)
        #expect(plan.count == 2)
        let first = try #require(plan.first)
        #expect(first.id == "neyesem.reminder.expiry.20270117")
        #expect(first.trigger.day == 17)
        #expect(first.trigger.hour == 9)
        #expect(first.trigger.minute == 0)
        #expect(first.repeats == false)
        #expect(first.title == "Yarın son günleri")
        #expect(first.body.hasPrefix("Lor ve Yoğurt için son gün yarın."))
        #expect(plan.last?.title == "Yarın son günü")
        #expect(plan.allSatisfy { $0.id.hasPrefix(ReminderPlanner.identifierPrefix) })
    }

    @Test("Past fire dates are skipped and the count is capped")
    func skipsPastAndCaps() throws {
        let calendar = try utc()
        let tomorrowExpiry = pantryItem("lor", expiresAt: try day(1, calendar)) // fire 2027-01-15 09:00 > 08:00
        let todayExpiry = pantryItem("yoğurt", expiresAt: try day(0, calendar)) // fire yesterday
        let planner = ExpiryReminderPlanner(calendar: calendar)
        let plan = planner.plan(inventory: [tomorrowExpiry, todayExpiry], now: stockDate)
        #expect(plan.map(\.id) == ["neyesem.reminder.expiry.20270115"])

        let many = try (1...15).map { pantryItem("ürün \($0)", expiresAt: try day($0 + 1, calendar)) }
        #expect(planner.plan(inventory: many, now: stockDate).count == ExpiryReminderPlanner.maxPending)
        #expect(planner.plan(inventory: many, now: stockDate, limit: 3).count == 3)
    }

    @Test("Many items on one day are summarised")
    func summarises() throws {
        let calendar = try utc()
        let expiry = try day(4, calendar)
        let items = ["labne", "yoğurt", "peynir", "tereyağı", "lor"].map { pantryItem($0, expiresAt: expiry) }
        let reminder = try #require(ExpiryReminderPlanner(calendar: calendar).plan(inventory: items, now: stockDate).first)
        #expect(reminder.body.contains("ve 2 ürün daha"))
    }
}

@Suite("Cook deduction with freshness")
struct CookDeductionFreshnessTests {
    private let omelette = Recipe(
        id: "omlet", title: "Omlet", summary: "", category: .kahvalti, cookingTimeMinutes: 10,
        difficulty: .easy, servings: 2,
        ingredients: [
            RecipeIngredient(name: "yumurta", quantity: 3, unit: .adet),
            RecipeIngredient(name: "peynir", quantity: 50, unit: .gram)
        ],
        steps: [RecipeStep(instruction: "Pişir.")]
    )

    @Test("Deducting keeps expiry and storage")
    func keepsFreshness() throws {
        let calendar = try utc()
        let expiry = try day(20, calendar)
        let eggs = pantryItem("yumurta", quantity: 6, unit: .adet, expiresAt: expiry, storage: .buzdolabi)
        let plan = CookDeductionPlanner.plan(for: omelette, inventory: [eggs])
        let after = plan.applied(to: [eggs], at: stockDate)
        #expect(after.first?.quantity == 3)
        #expect(after.first?.expiresAt == expiry)
        #expect(after.first?.storage == .buzdolabi)
    }

    @Test("Manual amounts apply only to manual checks; zero removes the item")
    func manualRemaining() throws {
        let eggs = pantryItem("yumurta", quantity: 6, unit: .adet)
        let cheese = pantryItem("peynir", quantity: 1, unit: .paket) // gram ↔ paket: manual check
        let plan = CookDeductionPlanner.plan(for: omelette, inventory: [eggs, cheese])
        #expect(plan.manualChecks.map(\.itemId) == [cheese.id])

        let halfLeft = plan.applied(to: [eggs, cheese], at: stockDate, manualRemaining: [cheese.id: 0.5, eggs.id: 99])
        #expect(halfLeft.first(where: { $0.id == eggs.id })?.quantity == 3)
        #expect(halfLeft.first(where: { $0.id == cheese.id })?.quantity == 0.5)

        let usedUp = plan.applied(to: [eggs, cheese], at: stockDate, manualRemaining: [cheese.id: 0])
        #expect(!usedUp.contains { $0.id == cheese.id })
    }
}
