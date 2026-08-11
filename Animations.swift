import SwiftUI

// Importers/Callers: Various views (HomeView, InventoryView, ScanView, etc.) use pressableButtonStyle, hoverLiftEffect, floatAnimation, pulseAnimation, shakeAnimation, animatedList, pageTransition
// Affected API: SwiftUI Animation, View extensions, ViewModifiers
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

// MARK: - Animation Constants
struct AnimationConstants {
    // Duration
    static let instant: Double = 0.05
    static let fast: Double = 0.1
    static let normal: Double = 0.2
    static let slow: Double = 0.3
    static let leisurely: Double = 0.4

    // Spring properties
    static let springDefault = SpringResponse(dampingFraction: 0.8, blendDuration: 0.0)
    static let springResponsive = SpringResponse(dampingFraction: 0.6, blendDuration: 0.0)
    static let springBouncy = SpringResponse(dampingFraction: 0.3, blendDuration: 0.0)
    static let springSlow = SpringResponse(dampingFraction: 0.5, blendDuration: 0.5)
}

// MARK: - Custom Transitions
extension AnyTransition {
    static var fadeAndScale: AnyTransition {
        .asymmetric(
            insertion: .scale(scale: 0.8).combined(with: .opacity),
            removal: .scale(scale: 0.8).combined(with: .opacity)
        )
    }

    static var slideAndFade: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }

    static var scaleFade: AnyTransition {
        .asymmetric(
            insertion: .scale(scale: 0.5).combined(with: .opacity),
            removal: .scale(scale: 0.5).combined(with: .opacity)
        )
    }
}

// MARK: - Animation Extensions
extension Animation {
    static func spring(_ response: Double = AnimationConstants.normal,
                      dampingFraction: Double = 0.8,
                      blendDuration: Double = 0.0) -> Animation {
        .spring(response: response, dampingFraction: dampingFraction, blendDuration: blendDuration)
    }

    static let snap: Animation = .spring(0.2, 0.6, 0)
    static let gentle: Animation = .spring(0.4, 0.6, 0)
    static let bouncy: Animation = .spring(0.3, 0.4, 0)
    static let smooth: Animation = .easeInOut(duration: 0.3)
}

// MARK: - View Extensions for Common Animations
extension View {
    /// Applies a spring scale effect when tapped
    func pressableButtonStyle(scale: CGFloat = 0.95) -> some View {
        self.buttonStyle(AnimatedButtonStyle(scaleEffect: scale))
    }

    /// Applies a hover lift effect (for macOS-style hover)
    @ViewBuilder
    func hoverLiftEffect() -> some View {
        #if os(iOS)
        self
        #else
        self.scaleEffect(1.0)
            .animation(.spring(0.2, 0.6, 0), value: UUID())
        #endif
    }

    /// Applies a float animation (gentle up/down motion)
    func floatAnimation() -> some View {
        FloatingAnimation()
            .overlay(self)
    }

    /// Applies a pulse animation (good for attention-getting elements)
    func pulseAnimation() -> some View {
        PulseAnimation()
            .overlay(self)
    }

    /// Applies shake animation (good for form validation errors)
    func shakeAnimation() -> some View {
        ShakeAnimation()
            .overlay(self)
    }
}

// MARK: - Animation State Helpers (for animations that need state)
private struct FloatingAnimation: View {
    @State private var isAnimating = false

    var body: some View {
        Color.clear
            .offset(y: isAnimating ? 0 : -5)
            .animation(
                Animation.easeInOut(duration: 2.0)
                    .repeatForever(autoreverses: true),
                value: isAnimating
            )
            .onAppear { isAnimating = true }
    }
}

private struct PulseAnimation: View {
    @State private var isAnimating = false

    var body: some View {
        Color.clear
            .scaleEffect(isAnimating ? 1.0 : 1.05)
            .animation(
                Animation.easeInOut(duration: 1.5)
                    .repeatForever(autoreverses: true),
                value: isAnimating
            )
            .onAppear { isAnimating = true }
    }
}

private struct ShakeAnimation: View {
    @State private var isAnimating = false

    var body: some View {
        Color.clear
            .offset(x: isAnimating ? 0 : -10)
            .animation(
                Animation.default.delay(0.01)
                    .repeatCount(3, autoreverses: true),
                value: isAnimating
            )
            .onAppear { isAnimating = true }
    }
}

// MARK: - Loading Indicators
struct PulseIndicator: View {
    @State private var isAnimating = false

    var body: some View {
        Circle()
            .fill(Color("AccentColor"))
            .frame(width: 8, height: 8)
            .scaleEffect(isAnimating ? 1.5 : 1.0)
            .opacity(isAnimating ? 0.5 : 1.0)
            .animation(
                Animation.easeInOut(duration: 1.2)
                    .repeatForever(autoreverses: true),
                value: isAnimating
            )
            .onAppear { isAnimating = true }
    }
}

struct RingLoader: View {
    @State private var rotation = 0.0
    let lineWidth: CGFloat

    init(lineWidth: CGFloat = 3) {
        self.lineWidth = lineWidth
    }

    var body: some View {
        Circle()
            .trim(from: 0, to: 0.7)
            .stroke(
                LinearGradient(
                    gradient: Gradient(colors: [Color("AccentColor"), Color.purple]),
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
            .rotationEffect(.degrees(rotation))
            .animation(
                Animation.linear(duration: 1.0)
                    .repeatForever(autoreverses: false),
                value: rotation
            )
            .onAppear { rotation = 360 }
            .frame(width: 30, height: 30)
    }
}

// MARK: - Animated Buttons
struct AnimatedButtonStyle: ButtonStyle {
    let scaleEffect: CGFloat
    let opacityChange: Double

    init(scaleEffect: CGFloat = 0.95, opacityChange: Double = 0.8) {
        self.scaleEffect = scaleEffect
        self.opacityChange = opacityChange
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scaleEffect : 1.0)
            .opacity(configuration.isPressed ? opacityChange : 1.0)
            .animation(.spring(0.2, 0.6, 0), value: configuration.isPressed)
    }
}

// MARK: - Animated List Modifiers
struct AnimatedListModifier: ViewModifier {
    let insertionEdge: Edge
    let removalEdge: Edge

    func body(content: Content) -> some View {
        content
            .animation(.spring(0.3, 0.6, 0), value: UUID())
            .transition(.asymmetric(
                insertion: .move(edge: insertionEdge).combined(with: .opacity),
                removal: .move(edge: removalEdge).combined(with: .opacity)
            ))
    }
}

extension View {
    func animatedList(insertion: Edge = .top, removal: Edge = .bottom) -> some View {
        self.modifier(AnimatedListModifier(insertionEdge: insertion, removalEdge: removal))
    }
}

// MARK: - Page Transition Animations
struct PageTransition: ViewModifier {
    let isPresented: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPresented ? 1.0 : 0.9)
            .opacity(isPresented ? 1.0 : 0.0)
            .animation(.spring(0.3, 0.7, 0), value: isPresented)
    }
}

extension View {
    func pageTransition(isPresented: Bool) -> some View {
        self.modifier(PageTransition(isPresented: isPresented))
    }
}

// MARK: - Haptic Feedback Helper
import CoreHaptics

class HapticFeedback {
    static let shared = HapticFeedback()
    private var engine: CHHapticEngine?

    private init() {
        prepareHaptics()
    }

    func prepareHaptics() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }

        do {
            engine = try CHHapticEngine()
            try engine?.start()
        } catch {
            print("Haptic engine initialization failed: \(error)")
        }
    }

    func triggerSelection() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }

    func triggerSuccess() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }

    func triggerError() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.error)
    }

    func triggerWarning() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }

    func triggerImpact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
}