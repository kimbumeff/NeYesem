import Foundation
import Testing
@testable import NeYesemCore

@Suite("CategoryGuesser keywords")
struct CategoryKeywordTests {
    @Test("Spices, baking and pantry staples are categorized", arguments: [(String, FoodCategory)]([
        ("tarçın", .temelMalzemeler),
        ("sumak", .temelMalzemeler),
        ("kimyon", .temelMalzemeler),
        ("karanfil", .temelMalzemeler),
        ("yenibahar", .temelMalzemeler),
        ("zerdeçal", .temelMalzemeler),
        ("köri", .temelMalzemeler),
        ("susam", .temelMalzemeler),
        ("haşhaş", .temelMalzemeler),
        ("çörek otu", .temelMalzemeler),
        ("nar ekşisi", .temelMalzemeler),
        ("sirke", .temelMalzemeler),
        ("limon tuzu", .temelMalzemeler),
        ("isot", .temelMalzemeler),
        ("kekik", .temelMalzemeler),
        ("maya", .temelMalzemeler),
        ("vanilya", .tatliMalzemeleri),
        ("kakao", .tatliMalzemeleri),
        ("hindistan cevizi", .tatliMalzemeleri),
        ("nişasta", .tatliMalzemeleri),
        ("mısır nişastası", .tatliMalzemeleri),
        ("kabartma tozu", .tatliMalzemeleri),
        ("karbonat", .tatliMalzemeleri),
        ("çam fıstığı", .atistirmalik),
        ("tarhana", .kuruGida),
        ("salep", .icecek),
        ("pekmez", .kahvaltilik),
        ("tahin", .kahvaltilik)
    ]))
    func keywords(name: String, expected: FoodCategory) {
        #expect(CategoryGuesser.guess(name) == expected)
    }

    @Test("Longer keywords still win over the produce they contain")
    func longestWins() {
        #expect(CategoryGuesser.guess("limon") == .sebzeMeyve)
        #expect(CategoryGuesser.guess("mısır") == .sebzeMeyve)
        #expect(CategoryGuesser.guess("nar") == .sebzeMeyve)
    }
}
