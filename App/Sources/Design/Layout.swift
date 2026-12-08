import SwiftUI

// iPad / wide-window layout helpers.
//
// The app is universal (iPhone + iPad). Screens are designed for the iPhone column; on a regular
// width window (iPad full screen, wide Split View / Stage Manager panes) their content is kept in a
// centred, readable column instead of stretching edge to edge. On compact width (every iPhone,
// narrow iPad panes) these helpers are no-ops, so the iPhone layout is unchanged.

extension Theme {
    /// Widest content column on a regular-width window.
    static let readableWidth: CGFloat = 720
    /// Smallest recipe tile width in adaptive grids on regular-width windows.
    static let gridTileMinWidth: CGFloat = 200
}

extension View {
    /// Keeps a screen's content in a centred column of at most `maxWidth` points on regular-width
    /// windows. Apply it to the screen's root `ScrollView`, `List` or `Form` (next to
    /// `paperBackground()`): it insets the horizontal safe area, so the scroll area, its gestures
    /// and the background still span the whole window while rows and cards stay readable.
    func readableContentWidth(_ maxWidth: CGFloat = Theme.readableWidth) -> some View {
        modifier(ReadableContentWidth(maxWidth: maxWidth))
    }
}

private struct ReadableContentWidth: ViewModifier {
    let maxWidth: CGFloat
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var availableWidth: CGFloat = 0

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    /// Side inset that centres a `maxWidth` column; 0 on compact width or narrow windows.
    private var sideInset: CGFloat {
        guard isRegularWidth else { return 0 }
        return max(0, ((availableWidth - maxWidth) / 2).rounded(.down))
    }

    func body(content: Content) -> some View {
        content
            .safeAreaPadding(.horizontal, sideInset)
            .background {
                if isRegularWidth {
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { availableWidth = proxy.size.width }
                            .onChange(of: proxy.size.width) { _, width in availableWidth = width }
                    }
                }
            }
    }
}

/// Grid columns that keep the iPhone layout (`compact`) and switch to adaptive columns on
/// regular-width windows, so an iPad shows more tiles per row.
enum AdaptiveGridColumns {
    /// Columns for the current horizontal size class.
    static func columns(
        for sizeClass: UserInterfaceSizeClass?,
        compact: [GridItem],
        minimum: CGFloat = Theme.gridTileMinWidth,
        spacing: CGFloat,
        alignment: Alignment? = nil
    ) -> [GridItem] {
        guard sizeClass == .regular else { return compact }
        return [GridItem(.adaptive(minimum: minimum), spacing: spacing, alignment: alignment)]
    }
}
