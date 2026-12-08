import SwiftUI

// Motion tokens (docs/design/SYSTEM.md §3.8). Character: "lid settling" — short, decisive,
// damped, no bounce. Every token has a Reduce Motion substitute (opacity only or nothing).

enum Motion {
    /// Buttons and rows: opacity 1 → `Motion.pressedOpacity`. No scale.
    case press
    /// Checkbox fill, filter underline slide, toggles.
    case state
    /// Sheet content, toast in (opacity + `Motion.appearRise` rise).
    case appear
    /// Item "sits" into pantry/list (`Motion.settleDrop` drop + opacity), with a success haptic.
    case settle
    /// Shopping strike-through drawn leading → trailing.
    case strike
    /// Match/progress numerals, with `.contentTransition(.numericText())`.
    case count
    /// Plate from row into detail (zoom transition on iOS 18+, plain push on iOS 17).
    case hero

    /// Pressed opacity for buttons and rows.
    static let pressedOpacity: Double = 0.6
    /// Rise of appearing content (pt). Zero under Reduce Motion.
    static let appearRise: CGFloat = 8
    /// Drop of a settling item (pt). Zero under Reduce Motion.
    static let settleDrop: CGFloat = 2

    /// `Motion.plateTurn`: scroll-linked plate rotation on the detail screen (off under Reduce Motion).
    enum PlateTurn {
        static let maxDegrees: Double = 8
        static let minScale: CGFloat = 0.92
        static let scrollDistance: CGFloat = 240
    }

    /// The animation for this token, or its Reduce Motion substitute.
    func animation(reduceMotion: Bool) -> Animation {
        switch self {
        case .press:
            return .easeOut(duration: 0.12)
        case .state:
            return reduceMotion ? .linear(duration: 0.12) : .easeOut(duration: 0.18)
        case .appear:
            return reduceMotion ? .easeOut(duration: 0.2) : .easeOut(duration: 0.24)
        case .settle:
            return reduceMotion ? .easeOut(duration: 0.2) : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.28)
        case .strike:
            return reduceMotion ? .easeOut(duration: 0.15) : .easeOut(duration: 0.28)
        case .count:
            return .easeOut(duration: 0.24)
        case .hero:
            return .easeOut(duration: 0.28)
        }
    }
}

private struct MotionAnimation<Value: Equatable>: ViewModifier {
    let motion: Motion
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(motion.animation(reduceMotion: reduceMotion), value: value)
    }
}

/// Numeral that animates its digits (`Motion.count`); a cross-fade under Reduce Motion.
private struct CountTransition<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? ContentTransition.opacity : ContentTransition.numericText())
            .animation(Motion.count.animation(reduceMotion: reduceMotion), value: value)
    }
}

extension View {
    /// `.animation(_:value:)` with a motion token, honouring Reduce Motion.
    func motion<Value: Equatable>(_ motion: Motion, value: Value) -> some View {
        modifier(MotionAnimation(motion: motion, value: value))
    }

    /// Numeric content transition + `Motion.count` for changing numbers.
    func countTransition<Value: Equatable>(value: Value) -> some View {
        modifier(CountTransition(value: value))
    }
}

// MARK: - v1 motion helpers (kept so unmigrated screens compile; all are inert in v2)

extension View {
    /// v1 cascading entrance. Removed in v2 (SYSTEM.md §3.8): content is simply there.
    func staggeredAppear(_ index: Int) -> some View {
        self
    }

    /// v1 rail scale/fade. Removed in v2.
    func railScrollTransition() -> some View {
        self
    }

    /// v1 moving skeleton highlight. v2 skeletons are static (`SkeletonBlock`).
    func shimmering(active: Bool = true) -> some View {
        self
    }
}

/// v1 hopping food symbols. Removed in v2 (loading uses `LoadingLine`, empty states show nothing),
/// so this renders an empty, zero-size view. The parameters are kept for source compatibility.
struct FoodHopAnimation: View {
    var symbols: [String] = []
    var size: CGFloat = 22

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
    }
}
