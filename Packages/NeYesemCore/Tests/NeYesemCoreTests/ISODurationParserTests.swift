import Foundation
import Testing
@testable import NeYesemCore

@Suite("ISODurationParser")
struct ISODurationParserTests {
    @Test("ISO-8601 durations", arguments: [(String, Int)]([
        ("PT1H15M", 75),
        ("PT45M", 45),
        ("pt30m", 30),
        ("P0DT1H", 60),
        ("P1DT2H", 1560),
        ("PT90S", 2),
        ("PT0.5H", 30),
        ("PT0M", 0),
        ("PT1H30M0S", 90)
    ]))
    func iso(text: String, minutes: Int) {
        #expect(ISODurationParser.minutes(from: text) == minutes)
    }

    @Test("Human-written durations", arguments: [(String, Int)]([
        ("1 saat 15 dakika", 75),
        ("45 dk", 45),
        ("90min", 90),
        ("1,5 saat", 90),
        ("2 hours", 120)
    ]))
    func human(text: String, minutes: Int) {
        #expect(ISODurationParser.minutes(from: text) == minutes)
    }

    @Test("Garbage is rejected", arguments: ["", "P", "PT", "PTXM", "abc", "15"])
    func invalid(text: String) {
        #expect(ISODurationParser.minutes(from: text) == nil)
    }

    @Test("Absurdly long durations are rejected")
    func tooLong() {
        #expect(ISODurationParser.minutes(from: "P2Y") == nil)
    }
}
