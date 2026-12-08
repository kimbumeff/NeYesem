import SwiftUI

// Short branded intro (docs/design/screens/onboarding.md "Açılış animasyonu"): on paper, one
// plate slides in from the trailing edge and settles in the top-leading column next to the
// Archivo "Ne Yesem?" wordmark; about 600 ms, then it fades away over the app.
// - Reduce Motion: no sliding or turning; the mark simply fades in and out.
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay {
            if isShowing {
                LaunchAnimationView {
                    withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) {
                        isShowing = false
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
    }
}

/// The intro itself. `onFinished` is called when the mark has played (≈0.6 s); the caller
/// fades it out.
struct LaunchAnimationView: View {
    var onFinished: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSettled = false

    /// Plate diameter (scaled with Dynamic Type by `PlateImage`).
    private static let plate: Plate = .l
    /// How far right of its resting place the plate starts.
    private static let slideDistance: CGFloat = 240
    private static let settleDuration: Double = 0.36
    private static let holdMilliseconds = 600

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.paper.ignoresSafeArea()
            VStack(alignment: .leading, spacing: Space.s4) {
                Rule(.heavy)
                HStack(alignment: .center, spacing: Space.s4) {
                    PlateImage(assetName: "recipe-menemen", title: "Ne Yesem?", size: Self.plate)
                        .offset(x: isSettled || reduceMotion ? 0 : Self.slideDistance)
                        .opacity(isSettled ? 1 : 0)
                    Text(verbatim: "Ne Yesem?")
                        .typeStyle(.display)
                        .foregroundStyle(Color.ink)
                        .opacity(isSettled ? 1 : 0)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Dolabında ne varsa, sofrada o var")
                    .typeStyle(.lede)
                    .foregroundStyle(Color.inkSoft)
                    .opacity(isSettled ? 1 : 0)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .screenMargin()
            .padding(.top, Space.s16)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ne Yesem?")
        .accessibilityIdentifier("launch_animation")
        .task { await play() }
    }

    private func play() async {
        let animation: Animation = reduceMotion
            ? Motion.appear.animation(reduceMotion: true)
            : .timingCurve(0.2, 0.8, 0.2, 1, duration: Self.settleDuration)
        withAnimation(animation) {
            isSettled = true
        }
        try? await Task.sleep(for: .milliseconds(Self.holdMilliseconds))
        onFinished()
    }
}

#Preview {
    LaunchAnimationView()
}
