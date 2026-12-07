import SwiftUI

/// One confetti piece or food emoji flung from the burst point. Values are fixed at creation;
/// the position is a pure function of elapsed time, so drawing never mutates state.
private struct ConfettiParticle {
    let angle: Double
    let speed: Double
    let spin: Double
    let width: CGFloat
    let height: CGFloat
    let colorIndex: Int
    /// Index into `CelebrationOverlay.emojis`, or nil for a paper strip.
    let emojiIndex: Int?
    let delay: Double

    static let gravity: Double = 1100
    static let lifetime: Double = 2.2

    static func burst(count: Int, emojiCount: Int, colorCount: Int) -> [ConfettiParticle] {
        (0..<count).map { index in
            let isEmoji = index % 6 == 0
            return ConfettiParticle(
                // Upward fan (-170°…-10°) so pieces rise, then fall.
                angle: Double.random(in: (-Double.pi * 0.94)...(-Double.pi * 0.06)),
                speed: Double.random(in: 520...1050),
                spin: Double.random(in: -9...9),
                width: CGFloat.random(in: 7...12),
                height: CGFloat.random(in: 12...20),
                colorIndex: index % max(colorCount, 1),
                emojiIndex: isEmoji ? (index / 6) % max(emojiCount, 1) : nil,
                delay: Double.random(in: 0...0.12)
            )
        }
    }

    /// Position, rotation and opacity at `elapsed` seconds, or nil before/after its life.
    func frame(elapsed: Double, origin: CGPoint) -> (point: CGPoint, rotation: Angle, opacity: Double)? {
        let t = elapsed - delay
        guard t >= 0, t <= Self.lifetime else { return nil }
        // Air drag: velocity decays, gravity keeps pulling.
        let drag = 1.6
        let travelled = (1 - exp(-drag * t)) / drag
        let x = origin.x + CGFloat(cos(angle) * speed * travelled)
        let y = origin.y + CGFloat(sin(angle) * speed * travelled + 0.5 * Self.gravity * t * t * 0.55)
        let fadeStart = Self.lifetime * 0.65
        let opacity = t < fadeStart ? 1 : max(0, 1 - (t - fadeStart) / (Self.lifetime - fadeStart))
        return (point: CGPoint(x: x, y: y), rotation: Angle.radians(spin * t), opacity: opacity)
    }
}

/// Confetti + emoji burst with a short message card. Under Reduce Motion only the card appears
/// (no particles). Hit testing is off for the particles; tapping the card dismisses it.
struct CelebrationOverlay: View {
    let message: String
    var onDismiss: () -> Void = {}

    static let emojis = ["🎉", "🍅", "🥕", "🍋", "🧡"]
    private static let colors: [Color] = [.tomato, .saffron, .olive, .plum, .amber]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startDate = Date()
    @State private var particles: [ConfettiParticle] = ConfettiParticle.burst(
        count: 72,
        emojiCount: CelebrationOverlay.emojis.count,
        colorCount: CelebrationOverlay.colors.count
    )
    @State private var isCardVisible = false

    var body: some View {
        ZStack {
            if !reduceMotion {
                confetti
            }
            messageCard
                .scaleEffect(isCardVisible || reduceMotion ? 1 : 0.85)
                .opacity(isCardVisible ? 1 : 0)
        }
        .onAppear {
            startDate = Date()
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.7)) {
                isCardVisible = true
            }
            AccessibilityNotification.Announcement(message).post()
        }
    }

    private var confetti: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let elapsed = timeline.date.timeIntervalSince(startDate)
                let origin = CGPoint(x: size.width / 2, y: size.height * 0.45)
                let resolvedEmojis = Self.emojis.map { context.resolve(Text($0).font(.system(size: 30))) }
                for particle in particles {
                    guard let frame = particle.frame(elapsed: elapsed, origin: origin) else { continue }
                    var piece = context
                    piece.opacity = frame.opacity
                    piece.translateBy(x: frame.point.x, y: frame.point.y)
                    piece.rotate(by: frame.rotation)
                    if let emojiIndex = particle.emojiIndex, resolvedEmojis.indices.contains(emojiIndex) {
                        piece.draw(resolvedEmojis[emojiIndex], at: .zero)
                    } else {
                        let rect = CGRect(x: -particle.width / 2, y: -particle.height / 2, width: particle.width, height: particle.height)
                        piece.fill(
                            Path(roundedRect: rect, cornerRadius: 2),
                            with: .color(Self.colors[particle.colorIndex % Self.colors.count])
                        )
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var messageCard: some View {
        Button(action: onDismiss) {
            HStack(spacing: 12) {
                Text("🎉")
                    .font(.system(size: 34))
                    .accessibilityHidden(true)
                Text(message)
                    .font(.display(20))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
            .cardSurface(radius: 24)
        }
        .buttonStyle(PressableCardStyle())
        .padding(.horizontal, 32)
        .accessibilityLabel(message)
        .accessibilityHint("Kapatmak için dokun")
        .accessibilityIdentifier("celebration_card")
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
                .animation(.easeOut(duration: 0.25), value: isPresented)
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
    /// Confetti burst + message, success haptic, auto-dismiss after `duration`.
    /// Use for: recipe finished cooking, first pantry fill, shopping list completed.
    func celebration(isPresented: Binding<Bool>, message: String, duration: Duration = .seconds(2.6)) -> some View {
        modifier(CelebrationModifier(isPresented: isPresented, message: message, duration: duration))
    }
}

/// Celebrates once, the first time the pantry reaches `threshold` items (never under UI tests,
/// never for pantries that were already full before this feature shipped).
private struct FirstPantryFillCelebration: ViewModifier {
    static let celebratedKey = "growth.firstPantryFillCelebrated"
    let itemCount: Int
    let threshold: Int

    @AppStorage(FirstPantryFillCelebration.celebratedKey) private var hasCelebrated = false
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .celebration(isPresented: $isPresented, message: String(localized: "Dolabın hazır! Şimdi tariflere bakalım 🍳"))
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
