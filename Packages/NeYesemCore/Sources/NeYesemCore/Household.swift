import Foundation

/// Household invite codes ("Evim"): 8 characters from an alphabet without look-alikes
/// (no 0/O, no 1/I), shown as "ABCD-EFGH". Pure logic so it can be tested on Linux; the
/// Firestore rules accept exactly the same shape (`^[A-HJ-NP-Z2-9]{8}$`).
public enum InviteCode {
    /// 32 symbols: A–Z without I and O, digits 2–9.
    public static let alphabet: [Character] = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    public static let length = 8
    /// How long an invite stays usable.
    public static let lifetime: TimeInterval = 7 * 24 * 60 * 60

    private static let allowed = Set(alphabet)
    private static let groupSize = 4

    // MARK: Generation

    /// A fresh code. Pass a seeded generator in tests; production uses the system CSPRNG.
    public static func generate<Generator: RandomNumberGenerator>(using generator: inout Generator) -> String {
        String((0..<length).map { _ in alphabet[Int.random(in: 0..<alphabet.count, using: &generator)] })
    }

    public static func generate() -> String {
        var generator = SystemRandomNumberGenerator()
        return generate(using: &generator)
    }

    // MARK: Input

    /// Uppercases and removes spaces and dashes (any kind), so "abcd-efgh" or "ABCD EFGH" become "ABCDEFGH".
    /// Lowercase Turkish "ı" maps to "I", which is then rejected by `isValid` like any other unknown symbol.
    public static func normalize(_ input: String) -> String {
        let separators: Set<Character> = ["-", "‐", "‑", "‒", "–", "—", "_"]
        return String(
            input.uppercased()
                .filter { !$0.isWhitespace && !separators.contains($0) }
        )
    }

    /// True only for an already normalized code of the right length and alphabet.
    public static func isValid(_ code: String) -> Bool {
        code.count == length && code.allSatisfy { allowed.contains($0) }
    }

    /// Reads a code from what the user typed or pasted: the code alone in any spacing/case, or the
    /// whole share message ("Ne Yesem? evime katıl: ABCD-EFGH"). Nil when no valid code is found.
    public static func parse(_ input: String) -> String? {
        let whole = normalize(input)
        if isValid(whole) { return whole }
        let tokens = input
            .split(whereSeparator: { $0.isWhitespace || $0 == ":" || $0 == "," || $0 == ";" })
            .map { normalize(String($0)) }
            .filter { !$0.isEmpty }
        // The code comes last in the share message; also accept "ABCD EFGH" split into two tokens.
        for index in tokens.indices.reversed() {
            if isValid(tokens[index]) { return tokens[index] }
            if index > tokens.startIndex {
                let joined = tokens[index - 1] + tokens[index]
                if isValid(joined) { return joined }
            }
        }
        return nil
    }

    // MARK: Display

    /// "ABCDEFGH" → "ABCD-EFGH". Anything that is not a valid code is returned unchanged.
    public static func formatted(_ code: String) -> String {
        guard isValid(code) else { return code }
        let characters = Array(code)
        return String(characters[0..<groupSize]) + "-" + String(characters[groupSize...])
    }

    /// Text shared through the share sheet.
    public static func shareMessage(for code: String) -> String {
        "Ne Yesem? evime katıl: \(formatted(code))"
    }

    // MARK: Expiry

    public static func expiry(from createdAt: Date) -> Date {
        createdAt.addingTimeInterval(lifetime)
    }

    /// An invite is usable strictly before its expiry (the rules check `expiresAt > request.time`).
    public static func isExpired(expiresAt: Date, now: Date) -> Bool {
        now >= expiresAt
    }
}
