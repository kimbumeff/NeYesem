import SwiftUI

/// Keys of one-time celebrations.
enum CelebrationMoments {
    /// Set once the first pantry fill was celebrated, or when onboarding filled the pantry itself.
    static let firstPantryFillKey = "growth.firstPantryFillCelebrated"
}

/// Celebration (UX.md §6.6): a plate slides in from the trailing edge and settles, with one
/// headline ("Dolabın hazır." / "Afiyet olsun."). No confetti, no emoji, no glow. Paper veil over
/// the app; tapping anywhere dismisses. Under Reduce Motion the plate only fades in.
struct CelebrationOverlay: View {
    let message: String
    var onDismiss: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSettled = false

    /// Start offset of the plate, to the right of its resting place.
    private static let slideDistance: CGFloat = 320
    private static let settleDuration: Double = 0.36
    /// The paper veil leaves a hint of the screen underneath.
    private static let veilOpacity: Double = 0.96

    /// The message without emoji (callers' strings may still carry them).
    private var plainMessage: String {
        let kept = message.unicodeScalars.filter { scalar in
            !(scalar.properties.isEmojiPresentation || scalar.properties.isEmojiModifier
                || scalar.value == 0xFE0F || scalar.value == 0x200D)
        }
        return String(String.UnicodeScalarView(kept)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        Button(action: onDismiss) {
            VStack(alignment: .leading, spacing: Space.s5) {
                Spacer(minLength: 0)
                plate
                Rule(.heavy)
                Text(verbatim: plainMessage)
                    .typeStyle(.title1)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(isSettled ? 1 : 0)
                Spacer(minLength: 0)
            }
            .screenMargin()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Color.paper.opacity(Self.veilOpacity).ignoresSafeArea())
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityLabel(Text(verbatim: plainMessage))
        .accessibilityHint("Kapatmak için dokun")
        .accessibilityIdentifier("celebration_card")
        .onAppear {
            let animation: Animation = reduceMotion
                ? Motion.appear.animation(reduceMotion: true)
                : .timingCurve(0.2, 0.8, 0.2, 1, duration: Self.settleDuration)
            withAnimation(animation) {
                isSettled = true
            }
            AccessibilityNotification.Announcement(plainMessage).post()
        }
    }

    private var plate: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.ruleStrong, lineWidth: 1)
            Circle()
                .strokeBorder(Color.rule, lineWidth: 1)
                .padding(Space.s5)
        }
        .frame(width: Plate.l.diameter, height: Plate.l.diameter)
        .offset(x: isSettled || reduceMotion ? 0 : Self.slideDistance)
        .opacity(isSettled ? 1 : 0)
        .accessibilityHidden(true)
    }
}

private struct CelebrationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let message: String
    let duration: Duration

    func body(content: Content) -> some View {
        content
            .overlay {
                ZStack {
                    if isPresented {
                        CelebrationOverlay(message: message, onDismiss: { isPresented = false })
                            .transition(.opacity)
                    }
                }
                .motion(.appear, value: isPresented)
            }
            .sensoryFeedback(.success, trigger: isPresented) { _, newValue in newValue }
            .task(id: isPresented) {
                guard isPresented else { return }
                try? await Task.sleep(for: duration)
                guard !Task.isCancelled else { return }
                isPresented = false
            }
    }
}

extension View {
    /// Plate settles in + one headline, success haptic, auto-dismiss after `duration`.
    /// Use for: recipe finished cooking, first pantry fill, shopping list completed.
    func celebration(isPresented: Binding<Bool>, message: String, duration: Duration = .seconds(1.6)) -> some View {
        modifier(CelebrationModifier(isPresented: isPresented, message: message, duration: duration))
    }
}

/// Celebrates once, the first time the pantry reaches `threshold` items (never under UI tests,
/// never for pantries that were already full before this feature shipped).
private struct FirstPantryFillCelebration: ViewModifier {
    static let celebratedKey = CelebrationMoments.firstPantryFillKey
    let itemCount: Int
    let threshold: Int

    @AppStorage(FirstPantryFillCelebration.celebratedKey) private var hasCelebrated = false
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .celebration(isPresented: $isPresented, message: String(appLocalized: "Dolabın hazır! Şimdi tariflere bakalım 🍳"))
            .onChange(of: itemCount) { oldValue, newValue in
                guard !hasCelebrated,
                      !ProcessInfo.processInfo.arguments.contains("-uiTesting"),
                      oldValue < threshold, newValue >= threshold else { return }
                hasCelebrated = true
                isPresented = true
            }
    }
}

extension View {
    /// e.g. on `RootView`: `.firstPantryFillCelebration(itemCount: store.inventory.count)`.
    func firstPantryFillCelebration(itemCount: Int, threshold: Int = 5) -> some View {
        modifier(FirstPantryFillCelebration(itemCount: itemCount, threshold: threshold))
    }
}
