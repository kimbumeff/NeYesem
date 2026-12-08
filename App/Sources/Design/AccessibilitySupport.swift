import SwiftUI

// Small accessibility helpers shared by the screens. Everything here is a no-op at the default
// text size, so screenshots stay identical; it only kicks in for larger Dynamic Type settings.

/// A fixed-size system font that follows Dynamic Type (same point size at the default setting).
private struct ScaledSystemFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let maximum: CGFloat?
    private let weight: Font.Weight
    private let design: Font.Design

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, relativeTo textStyle: Font.TextStyle, maximum: CGFloat?) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
        self.maximum = maximum
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        let resolved = maximum.map { min(size, $0) } ?? size
        return content.font(.system(size: resolved, weight: weight, design: design))
    }
}

extension View {
    /// `.font(.system(size:weight:design:))` that grows with Dynamic Type relative to `textStyle`.
    /// `maximum` caps the size where the glyph sits in a fixed frame (icons in circles, tiles).
    func scaledFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default,
        relativeTo textStyle: Font.TextStyle = .body,
        maximum: CGFloat? = nil
    ) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: design, relativeTo: textStyle, maximum: maximum))
    }

    /// Grows the tappable area by `inset` on `edges` without changing layout, for small icon
    /// buttons whose visual frame must stay below 44pt. Inside a ScrollView the grown area must
    /// still lie within the scroll view's bounds to receive touches.
    func expandedHitArea(_ inset: CGFloat, edges: Edge.Set = .all) -> some View {
        padding(edges, inset)
            .contentShape(Rectangle())
            .padding(edges, -inset)
    }
}

/// An HStack that turns into a VStack at accessibility text sizes (AX1…AX5), so side-by-side
/// content wraps instead of clipping.
struct AdaptiveStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let horizontalAlignment: HorizontalAlignment
    private let verticalAlignment: VerticalAlignment
    private let spacing: CGFloat?
    private let content: Content

    init(
        horizontalAlignment: HorizontalAlignment = .leading,
        verticalAlignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.horizontalAlignment = horizontalAlignment
        self.verticalAlignment = verticalAlignment
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: horizontalAlignment, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: verticalAlignment, spacing: spacing))
        layout { content }
    }
}
