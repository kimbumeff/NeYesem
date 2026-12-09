import Foundation
import Testing
@testable import NeYesemCore

@Suite("Daily AI budget")
struct DailyAIBudgetTests {
    private func utc() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        return calendar
    }

    private let noon = Date(timeIntervalSince1970: 1_800_014_400) // 2027-01-15 12:00 UTC

    @Test("No cap (0) always allows")
    func noCap() throws {
        let budget = DailyAIBudget(day: "2027-01-15", used: 10_000)
        #expect(budget.allows(cap: 0, at: noon, calendar: try utc()))
    }

    @Test("The cap stops requests for the rest of the day, a new day starts over")
    func capAndReset() throws {
        let calendar = try utc()
        var budget = DailyAIBudget()
        for _ in 0..<3 { budget = budget.recording(at: noon, calendar: calendar) }
        #expect(budget.used == 3)
        #expect(!budget.allows(cap: 3, at: noon, calendar: calendar))
        #expect(budget.allows(cap: 4, at: noon, calendar: calendar))

        let tomorrow = noon.addingTimeInterval(86_400)
        #expect(budget.allows(cap: 3, at: tomorrow, calendar: calendar))
        #expect(budget.recording(at: tomorrow, calendar: calendar).used == 1)
    }

    @Test("Day keys are zero-padded calendar days")
    func dayKey() throws {
        #expect(DailyAIBudget.dayKey(noon, calendar: try utc()) == "2027-01-15")
    }
}
