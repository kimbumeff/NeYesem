import NeYesemCore
import SwiftUI

/// v3 signature (SYSTEM.md §v3): an ingredient on a small `raised` disc, ringed by an arc whose
/// length is the share of shelf life left. Colour is never the only signal: callers always show
/// the word ("yarın", "2 gün") next to it. Decorative: hidden from VoiceOver.
struct FreshnessRing: View {
    let ingredient: String
    let daysLeft: Int?
    var diameter: CGFloat = 64

    /// Days that count as a full ring; anything fresher draws a full arc.
    static let fullRingDays = 14
    /// Shortest visible arc, so "today" still shows a coloured dot of ring.
    static let minimumArc = 0.08
    private static let lineWidth: CGFloat = 3
    private static let discInset: CGFloat = 6
    private static let objectInset: CGFloat = 10

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.rule, lineWidth: Self.lineWidth)
            // No date ("Tarih yok" or unknown): only the neutral track, so it never reads as "fresh".
            if daysLeft != nil {
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(tint, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            Circle()
                .fill(Color.raised)
                .padding(Self.discInset)
            PlateImage(ingredient: ingredient, size: .hero)
                .padding(Self.objectInset)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }

    private var fraction: CGFloat {
        guard let daysLeft else { return 1 }
        let share = Double(max(daysLeft, 0)) / Double(Self.fullRingDays)
        return CGFloat(min(1, max(Self.minimumArc, share)))
    }

    private var tint: Color { Self.tint(daysLeft: daysLeft) }

    /// Tomato for today/tomorrow (and passed), mustard for 2–3 days, olive when fresh or unknown.
    static func tint(daysLeft: Int?) -> Color {
        guard let daysLeft else { return .olive }
        switch daysLeft {
        case ...1: return .accent
        case 2...3: return .mustard
        default: return .olive
        }
    }

    /// "geçti", "bugün", "yarın", "N gün"; nil when the expiry is unknown.
    static func word(daysLeft: Int?) -> String? {
        guard let daysLeft else { return nil }
        switch daysLeft {
        case ..<0: return String(appLocalized: "geçti")
        case 0: return String(appLocalized: "bugün")
        case 1: return String(appLocalized: "yarın")
        default: return String(appLocalized: "\(daysLeft) gün")
        }
    }
}
