import Foundation
import Testing
@testable import NeYesemCore

/// Deterministic generator so generated codes are reproducible.
private struct SplitMix64: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Always returns the same value: drives `Int.random` to a fixed end of the range.
private struct ConstantGenerator: RandomNumberGenerator {
    let value: UInt64
    mutating func next() -> UInt64 { value }
}

@Suite("InviteCode")
struct InviteCodeTests {
    @Test("Alphabet has 32 unambiguous symbols")
    func alphabet() {
        #expect(InviteCode.alphabet.count == 32)
        #expect(Set(InviteCode.alphabet).count == 32)
        for ambiguous in ["0", "O", "1", "I"] as [Character] {
            #expect(!InviteCode.alphabet.contains(ambiguous))
        }
    }

    @Test("Generated codes are valid and reproducible with a seeded generator")
    func generation() {
        var first = SplitMix64(state: 42)
        var second = SplitMix64(state: 42)
        let codes = (0..<200).map { _ in InviteCode.generate(using: &first) }
        let again = (0..<200).map { _ in InviteCode.generate(using: &second) }
        #expect(codes == again)
        #expect(codes.allSatisfy(InviteCode.isValid))
        #expect(Set(codes).count > 190)
    }

    @Test("Generator extremes stay inside the alphabet")
    func extremes() {
        var low = ConstantGenerator(value: 0)
        var high = ConstantGenerator(value: .max)
        #expect(InviteCode.isValid(InviteCode.generate(using: &low)))
        #expect(InviteCode.isValid(InviteCode.generate(using: &high)))
    }

    @Test("System generator produces valid codes")
    func systemGenerator() {
        #expect(InviteCode.isValid(InviteCode.generate()))
    }

    @Test("Normalization uppercases and strips spaces and dashes", arguments: [
        ("abcd-efgh", "ABCDEFGH"),
        ("ABCD EFGH", "ABCDEFGH"),
        ("  ab cd–ef gh \n", "ABCDEFGH"),
        ("ABCD_EFGH", "ABCDEFGH")
    ])
    func normalization(input: String, expected: String) {
        #expect(InviteCode.normalize(input) == expected)
    }

    @Test("Validation rejects wrong length and ambiguous symbols", arguments: [
        "ABCDEFG", "ABCDEFGHJ", "ABCDEFG0", "ABCDEFGO", "ABCDEFG1", "ABCDEFGI", "abcdefgh", "ABCD-EFG", ""
    ])
    func invalid(code: String) {
        #expect(!InviteCode.isValid(code))
    }

    @Test("Validation accepts a normalized code")
    func valid() {
        #expect(InviteCode.isValid("ABCD2345"))
        #expect(InviteCode.isValid("ZZZZ9999"))
    }

    @Test("Parse reads typed codes and whole share messages", arguments: [
        ("abcd-efgh", "ABCDEFGH"),
        ("Ne Yesem? evime katıl: ABCD-EFGH", "ABCDEFGH"),
        ("Ne Yesem? evime katıl: ABCD-EFGH\n", "ABCDEFGH"),
        ("kod: abcd efgh", "ABCDEFGH")
    ])
    func parse(input: String, expected: String) {
        #expect(InviteCode.parse(input) == expected)
    }

    @Test("Parse returns nil when there is no valid code", arguments: [
        "", "merhaba", "Ne Yesem? evime katıl", "ABCD-EFG0", "ıııı-ıııı"
    ])
    func parseFails(input: String) {
        #expect(InviteCode.parse(input) == nil)
    }

    @Test("Formatting groups a valid code and leaves anything else alone")
    func formatting() {
        #expect(InviteCode.formatted("ABCDEFGH") == "ABCD-EFGH")
        #expect(InviteCode.formatted("ABC") == "ABC")
        #expect(InviteCode.shareMessage(for: "ABCDEFGH") == "Ne Yesem? evime katıl: ABCD-EFGH")
    }

    @Test("Round trip: formatted code parses back")
    func roundTrip() {
        var generator = SplitMix64(state: 7)
        for _ in 0..<50 {
            let code = InviteCode.generate(using: &generator)
            #expect(InviteCode.parse(InviteCode.formatted(code)) == code)
            #expect(InviteCode.parse(InviteCode.shareMessage(for: code)) == code)
        }
    }

    @Test("Invites expire after seven days, exactly at the boundary")
    func expiry() {
        let created = Date(timeIntervalSince1970: 1_800_000_000)
        let expires = InviteCode.expiry(from: created)
        #expect(expires.timeIntervalSince(created) == 7 * 24 * 60 * 60)
        #expect(!InviteCode.isExpired(expiresAt: expires, now: created))
        #expect(!InviteCode.isExpired(expiresAt: expires, now: expires.addingTimeInterval(-1)))
        #expect(InviteCode.isExpired(expiresAt: expires, now: expires))
        #expect(InviteCode.isExpired(expiresAt: expires, now: expires.addingTimeInterval(1)))
    }
}
