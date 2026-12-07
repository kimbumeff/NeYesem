import Foundation

/// Reads recipe durations from schema.org data: ISO-8601 durations ("PT1H15M", "P0DT45M")
/// and, as a fallback, the human text some sites put there ("1 saat 15 dk", "45 minutes").
public enum ISODurationParser {
    /// Longer values are treated as garbage (a year written as minutes, typos).
    public static let maxMinutes = 7 * 24 * 60

    /// Total minutes, rounded up; `nil` when the text is not a duration or is out of range.
    /// "PT0M" gives 0 so callers can add prep and cook times.
    public static func minutes(from text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parsedSeconds = isoSeconds(trimmed) ?? humanSeconds(trimmed)
        guard let seconds = parsedSeconds, seconds.isFinite, seconds >= 0 else { return nil }
        let minutes = (seconds / 60).rounded(.up)
        guard minutes <= Double(maxMinutes) else { return nil }
        return Int(minutes)
    }

    // MARK: ISO-8601

    /// "P[n]Y[n]M[n]W[n]DT[n]H[n]M[n]S" → seconds. Months count as 30 days.
    static func isoSeconds(_ text: String) -> Double? {
        let upper = text.uppercased()
        guard upper.hasPrefix("P"), upper.count > 1 else { return nil }
        var total: Double = 0
        var inTimePart = false
        var number = ""
        var sawComponent = false
        for character in upper.dropFirst() {
            if character == "T" {
                guard number.isEmpty, !inTimePart else { return nil }
                inTimePart = true
                continue
            }
            if character.isASCII, character.isNumber || character == "." || character == "," {
                number.append(character == "," ? "." : character)
                continue
            }
            guard let value = Double(number), value.isFinite, value >= 0,
                  let factor = isoFactor(character, inTimePart: inTimePart) else { return nil }
            total += value * factor
            number = ""
            sawComponent = true
        }
        guard number.isEmpty, sawComponent else { return nil }
        return total
    }

    static func isoFactor(_ designator: Character, inTimePart: Bool) -> Double? {
        if inTimePart {
            switch designator {
            case "H": return 3600
            case "M": return 60
            case "S": return 1
            default: return nil
            }
        }
        switch designator {
        case "Y": return 365 * 86400
        case "M": return 30 * 86400
        case "W": return 7 * 86400
        case "D": return 86400
        default: return nil
        }
    }

    // MARK: Human text

    /// Unit words after a number, folded to ASCII ("dakika", "saat", "min", "hours"…).
    static let humanUnits: [String: Double] = [
        "sn": 1, "saniye": 1, "s": 1, "sec": 1, "second": 1, "seconds": 1,
        "dk": 60, "dakika": 60, "dak": 60, "min": 60, "mins": 60, "minute": 60, "minutes": 60, "m": 60,
        "sa": 3600, "saat": 3600, "h": 3600, "hr": 3600, "hrs": 3600, "hour": 3600, "hours": 3600,
        "gun": 86400, "day": 86400, "days": 86400
    ]

    /// "1 saat 15 dakika", "45 dk", "1,5 hours", "90min" → seconds; `nil` without any number+unit pair.
    static func humanSeconds(_ text: String) -> Double? {
        let tokens = splitNumbersFromLetters(TextSearch.fold(text))
        var total: Double = 0
        var found = false
        var index = 0
        while index < tokens.count {
            if let value = Double(tokens[index].replacingOccurrences(of: ",", with: ".")),
               index + 1 < tokens.count,
               let factor = humanUnits[tokens[index + 1]] {
                total += value * factor
                found = true
                index += 2
            } else {
                index += 1
            }
        }
        return found ? total : nil
    }

    /// "1saat15dk" → ["1", "saat", "15", "dk"]; punctuation other than decimal separators splits.
    static func splitNumbersFromLetters(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var currentIsNumber = false
        for character in text {
            let isDigit = character.isASCII && (character.isNumber || character == "." || character == ",")
            let isLetter = character.isLetter
            guard isDigit || isLetter else {
                if !current.isEmpty { tokens.append(current) }
                current = ""
                continue
            }
            if !current.isEmpty, isDigit != currentIsNumber {
                tokens.append(current)
                current = ""
            }
            current.append(character)
            currentIsNumber = isDigit
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".,")) }.filter { !$0.isEmpty }
    }
}
