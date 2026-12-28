import SwiftUI

/// Shared surface for suggested meals and the corresponding recipe cover.
struct KitchenLinen: View {
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            LinearGradient(colors: [Color(light: 0xFFF3DF, dark: 0x31251E),
                                    Color(light: 0xF8D6BA, dark: 0x48271F)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            // A folded, checked napkin beneath the plate, cropped at the counter edge.
            Canvas { context, size in
                let step = Space.s6
                let stripe = GraphicsContext.Shading.color(Color.accent.opacity(0.12))
                for x in stride(from: CGFloat.zero, to: size.width, by: step) {
                    context.fill(Path(CGRect(x: x, y: 0, width: step / 2, height: size.height)), with: stripe)
                }
                for y in stride(from: CGFloat.zero, to: size.height, by: step) {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: step / 2)), with: stripe)
                }
            }
            .background(Color.raised.opacity(0.55))
            .rotationEffect(.degrees(-18))
            .offset(x: 0, y: Space.s10)
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0.33),
                                          .init(color: .black, location: 0.66)],
                                 startPoint: .leading, endPoint: .trailing))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
