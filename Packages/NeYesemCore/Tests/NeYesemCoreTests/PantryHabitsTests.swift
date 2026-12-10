import Foundation
import Testing
@testable import NeYesemCore

@Suite("Pantry habits")
struct PantryHabitsTests {
    private func utc() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        return calendar
    }

    private let january = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15
    private let february = Date(timeIntervalSince1970: 1_802_678_400) // 2027-02-15

    @Test("Frequent purchases: at least twice, most often first, minus what is excluded")
    func frequent() {
        var habits = PantryHabits.empty
        for _ in 0..<3 { habits = habits.recordingPurchases([("süt", "Süt")]) }
        for _ in 0..<2 { habits = habits.recordingPurchases([("ekmek", "Ekmek"), ("yumurta", "Yumurta")]) }
        habits = habits.recordingPurchases([("roka", "Roka")])

        #expect(habits.frequentPurchases(excluding: []).map(\.displayName) == ["Süt", "Ekmek", "Yumurta"])
        #expect(habits.frequentPurchases(excluding: ["süt"]).map(\.displayName) == ["Ekmek", "Yumurta"])
        #expect(habits.frequentPurchases(excluding: [], limit: 1).count == 1)
    }

    @Test("Used-up and wasted counts are kept per month")
    func monthly() throws {
        let calendar = try utc()
        let habits = PantryHabits.empty
            .recordingUsedUp(3, at: january, calendar: calendar)
            .recordingWasted(1, at: january, calendar: calendar)
            .recordingUsedUp(2, at: february, calendar: calendar)
        #expect(habits.outcome(at: january, calendar: calendar) == .init(usedUp: 3, wasted: 1))
        #expect(habits.outcome(at: february, calendar: calendar) == .init(usedUp: 2, wasted: 0))
        #expect(PantryHabits.monthKey(january, calendar: calendar) == "2027-01")
    }

    @Test("Undoing a wasted removal takes the count back, never below zero")
    func undoWasted() throws {
        let calendar = try utc()
        let habits = PantryHabits.empty
            .recordingWasted(2, at: january, calendar: calendar)
            .removingWasted(1, at: january, calendar: calendar)
        #expect(habits.outcome(at: january, calendar: calendar).wasted == 1)
        let floored = habits.removingWasted(5, at: january, calendar: calendar)
        #expect(floored.outcome(at: january, calendar: calendar).wasted == 0)
    }

    @Test("Habits survive a save and load")
    func coding() throws {
        let calendar = try utc()
        let habits = PantryHabits.empty
            .recordingPurchases([("süt", "Süt")])
            .recordingWasted(1, at: january, calendar: calendar)
        let decoded = try JSONDecoder().decode(PantryHabits.self, from: JSONEncoder().encode(habits))
        #expect(decoded == habits)
    }
}
