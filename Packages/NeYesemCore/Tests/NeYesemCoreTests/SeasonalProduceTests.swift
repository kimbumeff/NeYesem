import Foundation
import Testing
@testable import NeYesemCore

@Suite("SeasonalProduce")
struct SeasonalProduceTests {
    @Test("Produce in season", arguments: [(String, Int)]([
        ("domates", 7), ("karpuz", 8), ("mandalina", 1), ("mandalina", 12), ("ıspanak", 2), ("çilek", 5),
        ("Sivri Biber", 8), ("kırmızı biber", 8)
    ]))
    func inSeason(name: String, month: Int) {
        #expect(SeasonalProduce.isInSeason(name, month: month))
    }

    @Test("Produce out of season", arguments: [(String, Int)]([
        ("domates", 1), ("karpuz", 12), ("mandalina", 6), ("çilek", 11)
    ]))
    func outOfSeason(name: String, month: Int) {
        #expect(!SeasonalProduce.isInSeason(name, month: month))
    }

    @Test("Distinct foods and unknown names are never in season")
    func unknownNames() {
        #expect(!SeasonalProduce.isInSeason("pul biber", month: 7))
        #expect(!SeasonalProduce.isInSeason("domates salçası", month: 7))
        #expect(!SeasonalProduce.isInSeason("zzz bilinmeyen", month: 7))
        #expect(SeasonalProduce.months(for: "zzz bilinmeyen") == nil)
    }

    @Test("Invalid months are rejected")
    func invalidMonths() {
        #expect(!SeasonalProduce.isInSeason("domates", month: 0))
        #expect(!SeasonalProduce.isInSeason("domates", month: 13))
        #expect(SeasonalProduce.seasonalPicks(month: 13).isEmpty)
    }

    @Test("Picks for July are summer produce in Turkish order")
    func julyPicks() {
        let picks = SeasonalProduce.seasonalPicks(month: 7)
        #expect(picks.contains("karpuz"))
        #expect(picks.contains("domates"))
        #expect(!picks.contains("portakal"))
        #expect(picks == picks.sorted(by: TurkishCollation.areInIncreasingOrder))
    }

    @Test("Every month has something in season")
    func everyMonth() {
        #expect((1...12).allSatisfy { !SeasonalProduce.seasonalPicks(month: $0).isEmpty })
    }

    @Test("Month of a date follows the calendar")
    func monthOfDate() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        #expect(SeasonalProduce.month(of: Date(timeIntervalSince1970: 1_800_000_000), in: calendar) == 1)
    }
}
