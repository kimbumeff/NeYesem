import Foundation

/// Picks a few suggestions from a longer ranked list so a small surface (the home screen widget)
/// does not show the same alphabetical first recipes forever. The pick is a deterministic shuffle:
/// the same seed gives the same recipes (no flicker between reloads), a new day or a changed
/// pantry gives a new set.
public enum SuggestionRotation {
    public static func pick<Element>(_ items: [Element], count: Int, seed: UInt64) -> [Element] {
        guard count > 0 else { return [] }
        guard items.count > count else { return items }
        var shuffled = items
        var generator = SplitMix64(state: seed)
        for index in stride(from: shuffled.count - 1, to: 0, by: -1) {
            let other = Int(generator.next() % UInt64(index + 1))
            shuffled.swapAt(index, other)
        }
        return Array(shuffled.prefix(count))
    }

    /// Seed for "today, with this pantry": changes every calendar day and whenever items are
    /// added or removed.
    public static func seed(day: Date, pantryCount: Int, calendar: Calendar = .current) -> UInt64 {
        let dayNumber = calendar.ordinality(of: .day, in: .era, for: day) ?? 0
        return UInt64(truncatingIfNeeded: dayNumber) &* 1_000_003 &+ UInt64(truncatingIfNeeded: pantryCount)
    }
}

/// Small, fast, well-mixed PRNG; stable across launches and platforms (unlike `Hasher`).
struct SplitMix64 {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
