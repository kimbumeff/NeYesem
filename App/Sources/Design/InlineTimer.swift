import SwiftUI

/// Step timer that sits in the step's text column (docs/design/SYSTEM.md §5.11): big Archivo
/// numerals, a 2pt progress hairline (`cobalt` elapsed / `rule` remaining) and text buttons.
/// No ring, no card. Same inputs as the v1 `StepTimerCard`, so the cooking screen can swap it in;
/// it keeps the `cooking_timer_toggle` / `cooking_timer_reset` identifiers.
///
/// States: idle (`ink`, "Başlat"), running (`cobalt`), paused (`ink` + kicker "DURDU"),
/// done (`accent` "0:00" + kicker "HAZIR" + warning haptic).
struct InlineTimer: View {
    /// Total duration in seconds.
    let total: Int
    /// Seconds left.
    let remaining: Int
    let isRunning: Bool
    let isFinished: Bool
    /// Paused part-way or finished: "Sıfırla" is offered.
    let canReset: Bool
    let onToggle: () -> Void
    let onReset: () -> Void
    /// Optional "+1 dk"; hidden when `nil`.
    var onAddMinute: (() -> Void)? = nil

    static let progressHeight: CGFloat = 2
    static let minimumScale: CGFloat = 0.6

    private var isPaused: Bool { !isRunning && !isFinished && canReset }

    private var numeralColor: Color {
        if isFinished { return .accent }
        return isRunning ? .cobalt : .ink
    }

    private var fraction: CGFloat {
        guard total > 0 else { return 0 }
        return min(max(CGFloat(total - remaining) / CGFloat(total), 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            if isFinished {
                Kicker(String(appLocalized: "Hazır"), color: .accent)
            } else if isPaused {
                Kicker(String(appLocalized: "Durdu"))
            }

            Text(verbatim: RunningTimersStrip.clock(isFinished ? 0 : max(remaining, 0)))
                .typeStyle(.numeralXL)
                .foregroundStyle(numeralColor)
                .lineLimit(1)
                .minimumScaleFactor(InlineTimer.minimumScale)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Zamanlayıcı"))
                .accessibilityValue(Text(spokenRemaining))
                .accessibilityAddTraits(.updatesFrequently)

            progress

            HStack(spacing: Space.s5) {
                Button(toggleTitle, action: onToggle)
                    .accessibilityIdentifier("cooking_timer_toggle")
                if let onAddMinute, !isFinished {
                    Button(action: onAddMinute) {
                        Text("+1 dk")
                    }
                    .accessibilityLabel(Text("1 dakika ekle"))
                    .accessibilityIdentifier("cooking_timer_add_minute")
                }
                if canReset {
                    Button(String(appLocalized: "Sıfırla"), action: onReset)
                        .accessibilityIdentifier("cooking_timer_reset")
                }
            }
            .buttonStyle(TextButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sensoryFeedback(.warning, trigger: isFinished) { _, finished in finished }
    }

    /// Progress hairline, updated once per second without animation.
    private var progress: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.rule)
                Rectangle()
                    .fill(isFinished ? Color.accent : Color.cobalt)
                    .frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: InlineTimer.progressHeight)
        .accessibilityHidden(true)
    }

    private var toggleTitle: String {
        if isRunning { return String(appLocalized: "Durdur") }
        return isFinished ? String(appLocalized: "Yeniden") : String(appLocalized: "Başlat")
    }

    private var spokenRemaining: String {
        if isFinished { return String(appLocalized: "süre doldu") }
        let left: Int = max(remaining, 0)
        return String(appLocalized: "\(left / 60) dakika \(Int(left % 60)) saniye")
    }
}
