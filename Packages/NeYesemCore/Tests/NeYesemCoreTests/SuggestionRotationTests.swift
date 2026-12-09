import Foundation
import Testing
@testable import NeYesemCore

@Suite("SuggestionRotation")
struct SuggestionRotationTests {
    let items = Array(1...40)

    @Test("Short lists are returned as they are")
    func shortList() {
        #expect(SuggestionRotation.pick([1, 2, 3], count: 6, seed: 7) == [1, 2, 3])
        #expect(SuggestionRotation.pick(items, count: 0, seed: 7).isEmpty)
    }

    @Test("The same seed gives the same pick, without duplicates")
    func deterministic() {
        let first = SuggestionRotation.pick(items, count: 6, seed: 42)
        #expect(first == SuggestionRotation.pick(items, count: 6, seed: 42))
        #expect(first.count == 6)
        #expect(Set(first).count == 6)
    }

    @Test("Another day or another pantry size changes the pick")
    func changesWithSeed() {
        let calendar = Calendar(identifier: .gregorian)
        let today = Date(timeIntervalSince1970: 1_800_000_000)
        let tomorrow = today.addingTimeInterval(86_400)
        let base = SuggestionRotation.seed(day: today, pantryCount: 10, calendar: calendar)
        #expect(base != SuggestionRotation.seed(day: tomorrow, pantryCount: 10, calendar: calendar))
        #expect(base != SuggestionRotation.seed(day: today, pantryCount: 11, calendar: calendar))
        #expect(SuggestionRotation.pick(items, count: 6, seed: base)
            != SuggestionRotation.pick(items, count: 6, seed: base &+ 1))
    }

    @Test("It does not just keep the first six")
    func notAlphabeticalHead() {
        let picks = (0..<20).map { SuggestionRotation.pick(items, count: 6, seed: UInt64($0)) }
        #expect(picks.contains { $0 != Array(items.prefix(6)) })
        #expect(Set(picks.flatMap { $0 }).count > 12)
    }
}
