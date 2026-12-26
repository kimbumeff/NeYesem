import SwiftUI

// Animated logo intro (docs/design/screens/onboarding.md "Açılış animasyonu"). The system launch
// screen (project.yml `UILaunchScreen`: `LaunchBackground` + `LaunchLogo`) already shows the mark
// centred on paper while the app starts, so the first frame here is identical and the hand-off is
// invisible. Then the mark settles, the "Ne Yesem?" wordmark rises in under it, and the whole
// layer zooms slightly and fades into the app. About 0.9 s in total.
// - Reduce Motion: no scaling or rising; the wordmark fades in, the layer fades out.
// - UI tests (`-uiTesting`): never shown, so tests start on the tab bar immediately.
// Apply with `.launchAnimation()` on the root view.

extension View {
    /// Shows `LaunchAnimationView` above this view once per launch.
    func launchAnimation() -> some View {
        modifier(LaunchAnimationModifier())
    }
}

private struct LaunchAnimationModifier: ViewModifier {
    @State private var isShowing = !ProcessInfo.processInfo.arguments.contains("-uiTesting")

    func body(content: Content) -> some View {
        content.overlay {
            if isShowing {
                LaunchAnimationView { isShowing = false }
                    .zIndex(1)
            }
        }
    }
}

/// The intro itself. Calls `onFinished` once it has faded out completely.
struct LaunchAnimationView: View {
    var onFinished: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: Phase = .launchScreen

    private enum Phase: Int, Comparable {
        /// Identical to the system launch screen.
        case launchScreen
        /// Mark settled, wordmark in.
        case settled
        /// Zooming and fading into the app.
        case leaving

        static func < (lhs: Phase, rhs: Phase) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// Same point size as the `LaunchLogo` asset (120 pt; @2x 240 px, @3x 360 px).
    static let logoSize: CGFloat = 120
    private static let settledScale: CGFloat = 0.92
    private static let leavingScale: CGFloat = 1.12
    private static let settleDuration: Double = 0.32
    private static let holdDuration: Double = 0.28
    private static let leaveDuration: Double = 0.28

    var body: some View {
        ZStack {
            Color.paper
            Image("LaunchLogo")
                .resizable()
                .frame(width: Self.logoSize, height: Self.logoSize)
                .scaleEffect(logoScale)
                .overlay(alignment: .top) { wordmark }
        }
        // Full-screen centre, like the launch screen (which ignores the safe area).
        .ignoresSafeArea()
        .opacity(phase == .leaving ? 0 : 1)
        .allowsHitTesting(phase != .leaving)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ne Yesem?")
        .accessibilityIdentifier("launch_animation")
        .task { await play() }
    }

    private var wordmark: some View {
        Text(verbatim: String(appLocalized: "Ne Yesem?"))
            .typeStyle(.display)
            .foregroundStyle(Color.ink)
            .fixedSize()
            .opacity(phase >= .settled ? 1 : 0)
            .offset(y: phase >= .settled || reduceMotion ? 0 : Motion.appearRise * 2)
            // Hang the wordmark under the logo without moving the logo off-centre.
            .alignmentGuide(.top) { _ in -(Self.logoSize + Space.s4) }
    }

    private var logoScale: CGFloat {
        guard !reduceMotion else { return 1 }
        switch phase {
        case .launchScreen: return 1
        case .settled: return Self.settledScale
        case .leaving: return Self.leavingScale
        }
    }

    private func play() async {
        let settle: Animation = reduceMotion
            ? .easeOut(duration: Self.settleDuration)
            : .timingCurve(0.2, 0.8, 0.2, 1, duration: Self.settleDuration)
        withAnimation(settle) { phase = .settled }
        try? await Task.sleep(for: .seconds(Self.settleDuration + Self.holdDuration))
        withAnimation(.easeIn(duration: Self.leaveDuration)) { phase = .leaving }
        try? await Task.sleep(for: .seconds(Self.leaveDuration))
        onFinished()
    }
}

#Preview {
    LaunchAnimationView()
}
