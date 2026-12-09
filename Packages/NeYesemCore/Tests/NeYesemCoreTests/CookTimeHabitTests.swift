import Foundation
import Testing
@testable import NeYesemCore

@Suite("Cooking time habit")
struct CookTimeHabitTests {
    private func utc() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        return calendar
    }

    private let recipe = Recipe(
        id: "menemen", title: "Menemen", summary: "", category: .kahvalti, cookingTimeMinutes: 20,
        difficulty: .easy, servings: 2, ingredients: [RecipeIngredient(name: "yumurta")],
        steps: [RecipeStep(instruction: "Pişir.")]
    )

    private func entry(day: Int, hour: Int, minute: Int, _ calendar: Calendar) throws -> CookLogEntry {
        let date = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute)))
        return CookLogEntry(recipe: recipe, cookedAt: date)
    }

    @Test("The median dinner time, and a reminder an hour before on a quarter hour")
    func median() throws {
        let calendar = try utc()
        let entries = try [
            entry(day: 1, hour: 19, minute: 10, calendar), entry(day: 2, hour: 19, minute: 40, calendar),
            entry(day: 3, hour: 20, minute: 5, calendar), entry(day: 4, hour: 19, minute: 35, calendar),
            entry(day: 5, hour: 8, minute: 30, calendar) // breakfast, ignored
        ]
        #expect(CookTimeHabit.typicalDinnerMinute(entries, calendar: calendar) == 19 * 60 + 40)
        #expect(CookTimeHabit.suggestedReminderMinute(entries, calendar: calendar) == 18 * 60 + 30)
    }

    @Test("Too few dinners: no habit yet")
    func tooFew() throws {
        let calendar = try utc()
        let entries = try [entry(day: 1, hour: 19, minute: 0, calendar), entry(day: 2, hour: 20, minute: 0, calendar)]
        #expect(CookTimeHabit.typicalDinnerMinute(entries, calendar: calendar) == nil)
    }
}
