import SwiftUI

// Small, reusable motion pieces. Everything here respects Reduce Motion and avoids blurs, so it
// stays cheap inside scrolling content.

/// Fades and lifts content in once, delayed by its position so lists cascade.
/// Starts from a low (not zero) opacity so the view stays in the accessibility tree.
private struct StaggeredAppear: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0.15)
            .offset(y: isVisible || reduceMotion ? 0 : 18)
            .onAppear {
                guard !isVisible else { return }
                let delay = Double(min(index, 8)) * 0.06
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.82).delay(delay)) {
                    isVisible = true
                }
            }
    }
}

extension View {
    func staggeredAppear(_ index: Int) -> some View {
        modifier(StaggeredAppear(index: index))
    }

    /// Cards in horizontal rails shrink and fade slightly as they leave the viewport
    /// (fade only under Reduce Motion).
    func railScrollTransition() -> some View {
        modifier(RailScrollTransition())
    }

    /// Moving highlight used on skeleton placeholders while something loads.
    func shimmering(active: Bool = true) -> some View {
        modifier(Shimmer(isActive: active))
    }
}

private struct RailScrollTransition: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let scalesOut = !reduceMotion
        return content.scrollTransition(.interactive, axis: .horizontal) { view, phase in
            view
                .scaleEffect(phase.isIdentity || !scalesOut ? 1 : 0.93)
                .opacity(phase.isIdentity ? 1 : 0.75)
        }
    }
}

private struct Shimmer: ViewModifier {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if isActive && !reduceMotion {
            content.overlay {
                TimelineView(.animation) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    let phase = CGFloat(time.truncatingRemainder(dividingBy: 1.6) / 1.6)
                    GeometryReader { proxy in
                        LinearGradient(
                            colors: [Color.white.opacity(0), Color.white.opacity(0.55), Color.white.opacity(0)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: proxy.size.width * 0.6)
                        .offset(x: (proxy.size.width * 1.6) * phase - proxy.size.width * 0.6)
                    }
                }
                .mask { content }
                .allowsHitTesting(false)
            }
        } else {
            content
        }
    }
}

/// A row of food symbols that hop one after another, like ingredients tossed in a pan.
/// Static (but still colourful) under Reduce Motion.
struct FoodHopAnimation: View {
    var symbols: [String] = ["carrot.fill", "fish.fill", "leaf.fill", "frying.pan.fill", "birthday.cake.fill"]
    var size: CGFloat = 22
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let colors: [Color] = [.tomato, .saffron, .olive, .plum, .amber]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: size * 0.6) {
                ForEach(Array(symbols.enumerated()), id: \.offset) { index, symbol in
                    Image(systemName: symbol)
                        .font(.system(size: size, weight: .semibold))
                        .foregroundStyle(Self.colors[index % Self.colors.count])
                        .offset(y: reduceMotion ? 0 : hop(time: time, index: index))
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// 0 most of the time, a quick upward arc when it is this symbol's turn.
    private func hop(time: Double, index: Int) -> CGFloat {
        let cycle = 1.4
        let local = (time + Double(symbols.count - index) * 0.18).truncatingRemainder(dividingBy: cycle) / cycle
        guard local < 0.3 else { return 0 }
        return -CGFloat(sin(local / 0.3 * .pi)) * size * 0.55
    }
}
