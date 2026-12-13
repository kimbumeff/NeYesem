import NeYesemCore
import SwiftUI

/// How much of a recipe the user has (docs/design/SYSTEM.md §5.5): "5/6" in Archivo plus one dot
/// per required ingredient — filled `ink` = have, dashed `accent` ring = missing (readable without
/// colour). VoiceOver reads one element: "6 malzemeden 5'i elinde", value "eksik: süt".
struct MatchMark: View {
    enum Style {
        /// Hero: `numeralL`, 10pt dots, "tamam" or "eksik: …" line.
        case large
        /// Recipe rows: `numeralM`, 6pt dots, trailing-aligned.
        case compact
        /// In running text: `numeralS` + "elinde", no dots.
        case inline
    }

    let have: Int
    let total: Int
    /// Display names of the missing required ingredients (large style lists up to two).
    let missingNames: [String]
    var style: Style = .compact

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Most dots drawn; the rest is summarised as "+N".
    static let maxDots = 10
    /// Dots per line at accessibility text sizes (they wrap instead of shrinking).
    static let dotsPerLineAccessible = 6
    /// Missing names spelled out in the large style before "+N".
    static let maxMissingNames = 2

    init(have: Int, total: Int, missingNames: [String] = [], style: Style = .compact) {
        self.have = max(0, min(have, total))
        self.total = max(0, total)
        self.missingNames = missingNames
        self.style = style
    }

    init(match: RecipeMatch, style: Style = .compact) {
        self.init(
            have: match.ownedCount,
            total: match.ownedCount + match.missingCount,
            missingNames: match.missing.map(\.displayName),
            style: style
        )
    }

    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(matchMarkSpokenLabel))
            .accessibilityValue(Text(verbatim: matchMarkSpokenValue))
    }

    @ViewBuilder
    private var content: some View {
        switch style {
        case .large:
            VStack(alignment: .leading, spacing: Space.s2) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    fraction.typeStyle(.numeralL)
                    if isComplete {
                        Text("tamam")
                            .typeStyle(.footnote)
                            .foregroundStyle(Color.olive)
                    }
                }
                dots(diameter: 10)
                if !missingNames.isEmpty {
                    Text("eksik: \(matchMarkMissingList)")
                        .typeStyle(.meta)
                        .foregroundStyle(Color.accent)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .compact:
            VStack(alignment: .trailing, spacing: Space.s1) {
                fraction.typeStyle(.numeralM)
                dots(diameter: 6)
            }
        case .inline:
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                fraction.typeStyle(.numeralS)
                Text("elinde")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
            }
        }
    }

    private var isComplete: Bool { total > 0 && have == total }

    /// "5/6": numbers `ink`, slash `inkSoft`, one run each (never the `frac` feature).
    private var fraction: some View {
        (Text(verbatim: "\(have)").foregroundStyle(Color.ink)
            + Text(verbatim: "/").foregroundStyle(Color.inkSoft)
            + Text(verbatim: "\(total)").foregroundStyle(Color.ink))
            .lineLimit(1)
            .countTransition(value: have)
    }

    @ViewBuilder
    private func dots(diameter: CGFloat) -> some View {
        let shown = min(total, MatchMark.maxDots)
        let extra = total - shown
        let perLine = dynamicTypeSize.isAccessibilitySize ? MatchMark.dotsPerLineAccessible : MatchMark.maxDots
        let lines = stride(from: 0, to: shown, by: perLine).map { start in
            Array(start..<min(start + perLine, shown))
        }
        HStack(alignment: .bottom, spacing: Space.s1) {
            VStack(alignment: .leading, spacing: Space.s1) {
                ForEach(lines, id: \.self) { line in
                    HStack(spacing: Space.s1) {
                        ForEach(line, id: \.self) { index in
                            dot(isOwned: index < have, diameter: diameter)
                        }
                    }
                }
            }
            if extra > 0 {
                Text(verbatim: "+\(extra)")
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .motion(.count, value: have)
    }

    @ViewBuilder
    private func dot(isOwned: Bool, diameter: CGFloat) -> some View {
        if isOwned {
            Circle()
                .fill(Color.ink)
                .frame(width: diameter, height: diameter)
        } else {
            Circle()
                .strokeBorder(Color.accent, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
                .frame(width: diameter, height: diameter)
        }
    }

    /// "süt, yumurta +1"
    private var matchMarkMissingList: String {
        let names = missingNames.prefix(MatchMark.maxMissingNames).joined(separator: ", ")
        let rest = missingNames.count - MatchMark.maxMissingNames
        return rest > 0 ? "\(names) +\(rest)" : names
    }

    // MARK: VoiceOver

    /// "6 malzemeden 5'i elinde" / "5 of 6 ingredients on hand".
    private var matchMarkSpokenLabel: String {
        let matchMarkHaveWord: String = AppLocale.isTurkish ? MatchMark.turkishPossessive(have) : "\(have)"
        return String(appLocalized: "\(total) malzemeden \(matchMarkHaveWord) elinde")
    }

    /// "eksik: süt, yumurta" (empty when nothing is missing).
    private var matchMarkSpokenValue: String {
        guard !missingNames.isEmpty else { return "" }
        let matchMarkMissingAll: String = missingNames.joined(separator: ", ")
        return String(appLocalized: "eksik: \(matchMarkMissingAll)")
    }

    /// Number + Turkish 3rd-person possessive, following how the number is read aloud:
    /// 5 → "5'i", 6 → "6'sı", 3 → "3'ü", 9 → "9'u", 10 → "10'u", 40 → "40'ı".
    static func turkishPossessive(_ number: Int) -> String {
        let value = abs(number)
        let suffix: String
        if value == 0 {
            suffix = "ı"                                                 // sıfır
        } else if value % 10 != 0 {
            suffix = ["i", "si", "ü", "ü", "i", "sı", "si", "i", "u"][value % 10 - 1]
        } else if value % 100 != 0 {
            suffix = ["u", "si", "u", "ı", "si", "ı", "i", "i", "ı"][(value / 10) % 10 - 1]
        } else if value % 1000 != 0 {
            suffix = "ü"                                                 // yüz
        } else {
            suffix = "i"                                                 // bin
        }
        return "\(number)'\(suffix)"
    }
}
