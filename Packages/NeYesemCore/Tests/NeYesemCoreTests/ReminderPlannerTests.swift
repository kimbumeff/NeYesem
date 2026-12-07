import Foundation
import Testing
@testable import NeYesemCore

// Fixed UTC+3 (Türkiye, no DST): unambiguous wall-clock arithmetic and no tzdata needed on Linux CI.
private func istanbulCalendar() throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 3 * 3600))
    return calendar
}

private func at(_ calendar: Calendar, day: Int, hour: Int, minute: Int = 0) throws -> Date {
    try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)))
}

private func stocked(_ name: String, category: FoodCategory, added: Date) -> InventoryItem {
    InventoryItem(
        normalizedName: TextNormalizer.normalizeIngredient(name),
        displayName: TextNormalizer.capitalizedTurkish(name),
        quantity: nil,
        unit: nil,
        category: category,
        source: .manual,
        createdAt: added,
        updatedAt: added
    )
}

private func toBuy(_ name: String, checked: Bool = false, at date: Date) -> ShoppingItem {
    ShoppingItem(
        normalizedName: TextNormalizer.normalizeIngredient(name),
        displayName: TextNormalizer.capitalizedTurkish(name),
        isChecked: checked,
        source: .manual,
        createdAt: date
    )
}

private func simpleRecipe(_ id: String, _ names: [String]) -> Recipe {
    Recipe(
        id: id,
        title: id,
        summary: "",
        category: .anaYemek,
        cookingTimeMinutes: 20,
        difficulty: .easy,
        servings: 2,
        ingredients: names.map { RecipeIngredient(name: $0) },
        steps: [RecipeStep(instruction: "Pişir.")]
    )
}

private func cookable(_ recipes: [Recipe], with inventory: [InventoryItem]) -> [RecipeMatch] {
    RecipeMatcher().rank(recipes, inventory: inventory).filter { $0.tier == .canCookNow }
}

@Suite("ReminderPlanner")
struct ReminderPlannerTests {
    @Test("Nothing is planned while every reminder is off")
    func allOff() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let tomato = stocked("domates", category: .sebzeMeyve, added: try at(calendar, day: 1, hour: 9))
        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: .default, inventory: [tomato], shopping: [toBuy("süt", at: now)], cookableNow: [], now: now
        )
        #expect(plan.isEmpty)
        #expect(!ReminderSettings.default.isAnyEnabled)
    }

    @Test("Single waiting item: today's reminder with day count and recipe count")
    func finishUpSingle() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let tomato = stocked("domates", category: .sebzeMeyve, added: try at(calendar, day: 3, hour: 12))
        let salt = stocked("tuz", category: .temelMalzemeler, added: try at(calendar, day: 1, hour: 9))
        let inventory = [tomato, salt]
        let recipes = [simpleRecipe("salata", ["domates", "tuz"]), simpleRecipe("tuzlu", ["tuz"])]
        let settings = ReminderSettings.default.enabling(.finishUp, true)

        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: settings, inventory: inventory, shopping: [], cookableNow: cookable(recipes, with: inventory), now: now
        )

        let first = try #require(plan.first)
        #expect(first.id == "neyesem.reminder.finishup.20261207")
        #expect(first.kind == .finishUp)
        #expect(first.title == "Bunu bitirelim")
        #expect(first.body == "Domates 4 gündür dolabında bekliyor. Onunla yapabileceğin 1 tarif var.")
        #expect(first.trigger == DateComponents(year: 2026, month: 12, day: 7, hour: 18, minute: 0))
        #expect(!first.repeats)
    }

    @Test("Plans one reminder per day for the horizon, with growing day counts and unique ids")
    func finishUpHorizon() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let tomato = stocked("domates", category: .sebzeMeyve, added: try at(calendar, day: 3, hour: 12))
        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: ReminderSettings.default.enabling(.finishUp, true),
            inventory: [tomato], shopping: [], cookableNow: [], now: now
        )
        #expect(plan.count == ReminderPlanner.finishUpHorizonDays)
        #expect(Set(plan.map(\.id)).count == plan.count)
        #expect(plan.map(\.trigger.day) == [7, 8, 9])
        #expect(plan.map(\.body) == [4, 5, 6].map { "Domates \($0) gündür dolabında bekliyor. Bugün onu değerlendirmeye ne dersin?" })
    }

    @Test("When today's time has passed, the first reminder is tomorrow")
    func finishUpAfterTime() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 19)
        let tomato = stocked("domates", category: .sebzeMeyve, added: try at(calendar, day: 1, hour: 9))
        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: ReminderSettings.default.enabling(.finishUp, true),
            inventory: [tomato], shopping: [], cookableNow: [], now: now
        )
        #expect(plan.first?.trigger.day == 8)
        #expect(plan.first?.id == "neyesem.reminder.finishup.20261208")
    }

    @Test("Fresh items only appear on the day they reach the threshold; staples never")
    func finishUpThreshold() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let milk = stocked("süt", category: .sutUrunleri, added: try at(calendar, day: 6, hour: 12))
        let pasta = stocked("makarna", category: .kuruGida, added: try at(calendar, day: 1, hour: 9))
        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: ReminderSettings.default.enabling(.finishUp, true),
            inventory: [milk, pasta], shopping: [], cookableNow: [], now: now
        )
        #expect(plan.count == 1)
        #expect(plan.first?.trigger.day == 9)
        #expect(plan.first?.body.hasPrefix("Süt 3 gündür") == true)
    }

    @Test("Several items: oldest first, at most two named, the rest counted")
    func finishUpSeveral() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let inventory = [
            stocked("yoğurt", category: .sutUrunleri, added: try at(calendar, day: 3, hour: 10)),
            stocked("domates", category: .sebzeMeyve, added: try at(calendar, day: 2, hour: 10)),
            stocked("tavuk", category: .etTavuk, added: try at(calendar, day: 4, hour: 10))
        ]
        let recipes = [simpleRecipe("cacık", ["yoğurt"]), simpleRecipe("sos", ["domates"]), simpleRecipe("pilav", ["pirinç"])]
        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: ReminderSettings.default.enabling(.finishUp, true),
            inventory: inventory, shopping: [], cookableNow: cookable(recipes, with: inventory), now: now
        )
        let first = try #require(plan.first)
        #expect(first.title == "Bunları bitirelim")
        #expect(first.body == "Domates 5 gündür, Yoğurt 4 gündür dolabında bekliyor; 1 ürün daha sırada. Bunlarla yapabileceğin 2 tarif var.")
    }

    @Test("Two items are both named without a remainder")
    func finishUpTwo() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let inventory = [
            stocked("domates", category: .sebzeMeyve, added: try at(calendar, day: 2, hour: 10)),
            stocked("yoğurt", category: .sutUrunleri, added: try at(calendar, day: 3, hour: 10))
        ]
        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: ReminderSettings.default.enabling(.finishUp, true),
            inventory: inventory, shopping: [], cookableNow: [], now: now
        )
        #expect(plan.first?.body == "Domates 5 gündür, Yoğurt 4 gündür dolabında bekliyor. Bugün bunları değerlendirmeye ne dersin?")
    }

    @Test("Recipes that accept the item as a substitute are counted")
    func substituteCounted() {
        let pepper = stocked("sivri biber", category: .sebzeMeyve, added: Date(timeIntervalSince1970: 0))
        let dish = Recipe(
            id: "menemen", title: "Menemen", summary: "", category: .kahvalti, cookingTimeMinutes: 15,
            difficulty: .easy, servings: 2,
            ingredients: [RecipeIngredient(name: "biber", alternatives: ["sivri biber"])],
            steps: [RecipeStep(instruction: "Pişir.")]
        )
        let matches = cookable([dish], with: [pepper])
        #expect(ReminderPlanner.recipeCount(using: [pepper], in: matches) == 1)
    }

    @Test("Dinner reminder repeats daily at the chosen time with the cookable count")
    func dinner() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let egg = stocked("yumurta", category: .kahvaltilik, added: now)
        let recipes = [simpleRecipe("haşlama", ["yumurta"]), simpleRecipe("omlet", ["yumurta", "su"])]
        let settings = ReminderSettings.default
            .enabling(.dinner, true)
            .withTime(ReminderTime(hour: 19, minute: 15), for: .dinner)
        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: settings, inventory: [egg], shopping: [], cookableNow: cookable(recipes, with: [egg]), now: now
        )
        let reminder = try #require(plan.first)
        #expect(plan.count == 1)
        #expect(reminder.id == "neyesem.reminder.dinner")
        #expect(reminder.title == "Akşam ne pişirsem?")
        #expect(reminder.body == "Dolabındakilerle hemen yapabileceğin 2 tarif var. Bir göz at.")
        #expect(reminder.trigger == DateComponents(hour: 19, minute: 15))
        #expect(reminder.repeats)
    }

    @Test("Dinner copy adapts to an empty pantry and to zero cookable recipes")
    func dinnerFallbacks() throws {
        let planner = ReminderPlanner(calendar: try istanbulCalendar())
        let time = ReminderSettings.defaultDinnerTime
        #expect(planner.dinnerReminder(at: time, inventory: [], cookableCount: 0).body
            == "Dolabında neler olduğunu ekle, sana uygun tarifleri bulalım.")
        let egg = stocked("yumurta", category: .kahvaltilik, added: Date(timeIntervalSince1970: 0))
        #expect(planner.dinnerReminder(at: time, inventory: [egg], cookableCount: 0).body
            == "Tek bir malzeme eksikle yapabileceğin tarifler olabilir. Dolabına bir göz at.")
    }

    @Test("Shopping reminder: weekly trigger, only pending items, names listed")
    func shopping() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let list = [
            toBuy("süt", at: now), toBuy("yumurta", at: now), toBuy("ekmek", checked: true, at: now),
            toBuy("domates", at: now), toBuy("peynir", at: now), toBuy("zeytin", at: now)
        ]
        let settings = ReminderSettings.default
            .enabling(.shopping, true)
            .withShoppingWeekday(1)
            .withTime(ReminderTime(hour: 9, minute: 30), for: .shopping)
        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: settings, inventory: [], shopping: list, cookableNow: [], now: now
        )
        let reminder = try #require(plan.first)
        #expect(reminder.id == "neyesem.reminder.shopping")
        #expect(reminder.title == "Alışveriş listesi")
        #expect(reminder.body == "Süt, Yumurta, Domates ve 2 ürün daha listende seni bekliyor.")
        #expect(reminder.trigger == DateComponents(hour: 9, minute: 30, weekday: 1))
        #expect(reminder.repeats)
    }

    @Test("Shopping reminder short lists and empty lists")
    func shoppingShortAndEmpty() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let planner = ReminderPlanner(calendar: calendar)
        let settings = ReminderSettings.default.enabling(.shopping, true)
        let two = planner.shoppingReminder(settings: settings, shopping: [toBuy("süt", at: now), toBuy("un", at: now)])
        #expect(two?.body == "Süt ve Un listende seni bekliyor.")
        #expect(planner.shoppingReminder(settings: settings, shopping: []) == nil)
        #expect(planner.shoppingReminder(settings: settings, shopping: [toBuy("süt", checked: true, at: now)]) == nil)
    }

    @Test("All three together have unique identifiers with our prefix")
    func uniqueIds() throws {
        let calendar = try istanbulCalendar()
        let now = try at(calendar, day: 7, hour: 12)
        let settings = ReminderSettings.default.enabling(.finishUp, true).enabling(.dinner, true).enabling(.shopping, true)
        let plan = ReminderPlanner(calendar: calendar).plan(
            settings: settings,
            inventory: [stocked("domates", category: .sebzeMeyve, added: try at(calendar, day: 1, hour: 9))],
            shopping: [toBuy("süt", at: now)],
            cookableNow: [],
            now: now
        )
        #expect(plan.count == ReminderPlanner.finishUpHorizonDays + 2)
        #expect(Set(plan.map(\.id)).count == plan.count)
        #expect(plan.allSatisfy { $0.id.hasPrefix(ReminderPlanner.identifierPrefix) })
    }
}

@Suite("ReminderDiff")
struct ReminderDiffTests {
    private func reminder(_ id: String, body: String = "b") -> PlannedReminder {
        PlannedReminder(
            id: ReminderPlanner.identifierPrefix + id, kind: .dinner, title: "t", body: body,
            trigger: DateComponents(hour: 18, minute: 0), repeats: true
        )
    }

    @Test("Unchanged requests are kept, changed ones replaced, stale ones removed, foreign ones untouched")
    func diff() {
        let same = reminder("same")
        let changed = reminder("changed", body: "yeni")
        let added = reminder("added")
        let pending = [
            same.id: same.fingerprint,
            changed.id: reminder("changed", body: "eski").fingerprint,
            ReminderPlanner.identifierPrefix + "stale": "x",
            "other.app.thing": "y"
        ]
        let diff = ReminderDiff(planned: [same, changed, added], pendingFingerprints: pending)
        #expect(diff.toSchedule == [changed, added])
        #expect(diff.toRemove == [ReminderPlanner.identifierPrefix + "stale"])
        #expect(!diff.isEmpty)
    }

    @Test("Everything removed when nothing is planned; nothing to do when in sync")
    func emptyAndInSync() {
        let one = reminder("one")
        #expect(ReminderDiff(planned: [], pendingFingerprints: [one.id: one.fingerprint]).toRemove == [one.id])
        #expect(ReminderDiff(planned: [one], pendingFingerprints: [one.id: one.fingerprint]).isEmpty)
    }

    @Test("Fingerprint changes with the trigger")
    func fingerprintTrigger() {
        let a = reminder("x")
        let b = PlannedReminder(id: a.id, kind: a.kind, title: a.title, body: a.body,
                                trigger: DateComponents(hour: 18, minute: 30), repeats: true)
        #expect(a.fingerprint != b.fingerprint)
    }
}

@Suite("ReminderSettings")
struct ReminderSettingsTests {
    @Test("Defaults: all off, 18:00 / 17:30 / Cumartesi 10:00")
    func defaults() {
        let settings = ReminderSettings.default
        #expect(ReminderKind.allCases.allSatisfy { !settings.isEnabled($0) })
        #expect(settings.time(for: .finishUp).displayText == "18:00")
        #expect(settings.time(for: .dinner).displayText == "17:30")
        #expect(settings.time(for: .shopping).displayText == "10:00")
        #expect(ReminderSettings.weekdayName(settings.shoppingWeekday) == "Cumartesi")
    }

    @Test("Codable round trip and tolerant decoding of older payloads")
    func codable() throws {
        let settings = ReminderSettings.default
            .enabling(.dinner, true)
            .withTime(ReminderTime(hour: 20, minute: 5), for: .dinner)
            .withShoppingWeekday(3)
        let data = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(ReminderSettings.self, from: data) == settings)

        let old = Data(#"{"dinnerEnabled":true,"dinnerTime":{"hour":99,"minute":-4}}"#.utf8)
        let decoded = try JSONDecoder().decode(ReminderSettings.self, from: old)
        #expect(decoded.dinnerEnabled)
        #expect(decoded.dinnerTime == ReminderTime(hour: 23, minute: 0))
        #expect(decoded.finishUpTime == ReminderSettings.defaultFinishUpTime)
        #expect(!decoded.shoppingEnabled)
    }

    @Test("Values are clamped and updates leave other fields alone")
    func clampingAndUpdates() {
        #expect(ReminderSettings.default.withShoppingWeekday(12).shoppingWeekday == 7)
        #expect(ReminderSettings.default.withShoppingWeekday(-1).shoppingWeekday == 1)
        let updated = ReminderSettings.default.enabling(.shopping, true).withTime(ReminderTime(hour: 8, minute: 0), for: .finishUp)
        #expect(updated.shoppingEnabled)
        #expect(!updated.finishUpEnabled)
        #expect(updated.finishUpTime.displayText == "08:00")
        #expect(updated.dinnerTime == ReminderSettings.defaultDinnerTime)
        #expect(ReminderSettings.weekdayOrder.map(ReminderSettings.weekdayName).first == "Pazartesi")
    }

    @Test("ReminderTime converts to and from a date on a given day")
    func timeDateConversion() throws {
        let calendar = try istanbulCalendar()
        let day = try at(calendar, day: 7, hour: 3)
        let date = ReminderTime(hour: 18, minute: 45).date(on: day, calendar: calendar)
        #expect(ReminderTime(date: date, calendar: calendar) == ReminderTime(hour: 18, minute: 45))
        #expect(calendar.component(.day, from: date) == 7)
    }

    @Test("Turkish list joining and padding")
    func helpers() {
        #expect(ReminderPlanner.turkishList([]) == "")
        #expect(ReminderPlanner.turkishList(["A"]) == "A")
        #expect(ReminderPlanner.turkishList(["A", "B", "C"]) == "A, B ve C")
        #expect(ReminderPlanner.padded(7, 2) == "07")
        #expect(ReminderPlanner.padded(2026, 4) == "2026")
    }
}
