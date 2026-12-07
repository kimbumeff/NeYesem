import SwiftUI

// Short branded intro (roadmap #53): a steaming tomato pot and the serif "Ne Yesem?" wordmark
// on the warm paper background. About 1.15 s in total, then it fades away over the app.
// - Reduce Motion: no scaling, offsets or drawing; the mark simply fades in and out.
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
                    withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.3)) {
                        isShowing = false
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
    }
}

/// The intro itself. `onFinished` is called when the mark has played (≈0.85 s, 0.6 s with
/// Reduce Motion); the caller fades it out.
struct LaunchAnimationView: View {
    var onFinished: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var markVisible = false
    @State private var steamRising = false
    @State private var wordmarkVisible = false

    var body: some View {
        ZStack {
            LaunchBackdrop()
            VStack(spacing: 18) {
                SteamingPotMark(steamRising: steamRising, reduceMotion: reduceMotion)
                    .frame(width: 136, height: 136)
                    .scaleEffect(markVisible || reduceMotion ? 1 : 0.82)
                    .opacity(markVisible ? 1 : 0)
                VStack(spacing: 6) {
                    Text("Ne Yesem?")
                        .font(.system(size: 42, weight: .bold, design: .serif))
                        .foregroundStyle(Color.ink)
                    Text("Dolabında ne varsa, sofrada o var")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color.inkSoft)
                }
                .opacity(wordmarkVisible ? 1 : 0)
                .offset(y: wordmarkVisible || reduceMotion ? 0 : 10)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ne Yesem?")
        .accessibilityIdentifier("launch_animation")
        .task { await play() }
    }

    private func play() async {
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) {
                markVisible = true
                wordmarkVisible = true
            }
            try? await Task.sleep(for: .milliseconds(600))
        } else {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.68)) {
                markVisible = true
            }
            steamRising = true
            withAnimation(.easeOut(duration: 0.35).delay(0.18)) {
                wordmarkVisible = true
            }
            try? await Task.sleep(for: .milliseconds(850))
        }
        onFinished()
    }
}

// MARK: - Pieces

/// Cream paper with a soft saffron glow behind the mark.
private struct LaunchBackdrop: View {
    var body: some View {
        ZStack {
            Color.paper
            RadialGradient(
                colors: [Color.saffron.opacity(0.24), Color.tomato.opacity(0.07), Color.clear],
                center: .center,
                startRadius: 8,
                endRadius: 380
            )
        }
        .ignoresSafeArea()
    }
}

/// A tomato-red pot with three steam wisps, drawn with shapes only (no assets).
private struct SteamingPotMark: View {
    let steamRising: Bool
    let reduceMotion: Bool

    private var steamShown: Bool { steamRising || reduceMotion }

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.sunriseGradient)
                .opacity(0.16)
            VStack(spacing: 0) {
                steam
                    .padding(.bottom, 4)
                pot
                Capsule()
                    .fill(Color.saffron.opacity(0.35))
                    .frame(width: 118, height: 8)
                    .padding(.top, 4)
            }
            .offset(y: 4)
        }
    }

    private var steam: some View {
        HStack(spacing: 14) {
            ForEach(0..<3, id: \.self) { index in
                SteamWisp()
                    .trim(from: 0, to: steamShown ? 1 : 0)
                    .stroke(Color.inkSoft.opacity(0.5), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .frame(width: 12, height: index == 1 ? 34 : 26)
                    .offset(y: steamShown ? 0 : 6)
                    .opacity(steamShown ? 1 : 0)
                    .frame(height: 36, alignment: .bottom)
                    .animation(.easeOut(duration: 0.7).delay(Double(index) * 0.1), value: steamShown)
            }
        }
    }

    private var pot: some View {
        ZStack(alignment: .top) {
            HStack {
                handle
                Spacer()
                handle
            }
            .frame(width: 114)
            .offset(y: 14)
            UnevenRoundedRectangle(
                topLeadingRadius: 6,
                bottomLeadingRadius: 30,
                bottomTrailingRadius: 30,
                topTrailingRadius: 6,
                style: .continuous
            )
            .fill(Theme.tomatoGradient)
            .frame(width: 90, height: 54)
            .overlay(alignment: .topLeading) {
                Capsule()
                    .fill(Color.white.opacity(0.3))
                    .frame(width: 26, height: 6)
                    .offset(x: 14, y: 16)
            }
            .padding(.top, 6)
            Capsule()
                .fill(Color.tomatoDeep)
                .frame(width: 104, height: 12)
        }
        .frame(width: 114, height: 60, alignment: .top)
        .shadow(color: Color.shadowTint.opacity(0.18), radius: 10, x: 0, y: 6)
    }

    private var handle: some View {
        Capsule()
            .fill(Color.tomatoDeep)
            .frame(width: 16, height: 9)
    }
}

/// One S-shaped wisp, drawn bottom to top so `trim` makes it rise.
private struct SteamWisp: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.minY),
            control1: CGPoint(x: rect.minX - rect.width * 0.2, y: rect.maxY - rect.height * 0.35),
            control2: CGPoint(x: rect.maxX + rect.width * 0.2, y: rect.minY + rect.height * 0.35)
        )
        return path
    }
}

#Preview {
    LaunchAnimationView()
}
