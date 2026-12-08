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

    // v2 layout constants (docs/design/SYSTEM.md §3.1)

    /// Standard horizontal screen margin. Use `.screenMargin()` to get 16 on narrow phones.
    static let screenMargin: CGFloat = Space.s5
    /// Screen margin when the container is narrower than `narrowContainerWidth` (iPhone SE/mini).
    static let compactScreenMargin: CGFloat = Space.s4
    /// Container width below which `compactScreenMargin` applies.
    static let narrowContainerWidth: CGFloat = 390
    /// Gap between sections on a scrolling screen.
    static let sectionGap: CGFloat = Space.s10
    /// Vertical padding of list rows.
    static let rowPadding: CGFloat = Space.s3
    /// Minimum list row height (≥ 44 hit area).
    static let minRowHeight: CGFloat = 56
    /// Maximum text measure for reading roles (≈ 65 characters of New York 17).
    static let readingWidth: CGFloat = 600
    /// Minimum size of every tappable control.
    static let minHit: CGFloat = 44

    /// One device pixel, for hairlines: `Theme.hairline(displayScale)` with
    /// `@Environment(\.displayScale)`.
    static func hairline(_ displayScale: CGFloat) -> CGFloat {
        1 / max(displayScale, 1)
    }
}

extension View {
    /// Horizontal screen margin: 20pt, or 16pt when the container is narrower than 390pt.
    /// Reads the container width (no `UIScreen`).
    func screenMargin() -> some View {
        modifier(ScreenMargin())
    }
}

private struct ScreenMargin: ViewModifier {
    @State private var containerWidth: CGFloat = 0

    private var margin: CGFloat {
        guard containerWidth > 0, containerWidth < Theme.narrowContainerWidth else { return Theme.screenMargin }
        return Theme.compactScreenMargin
    }

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, margin)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { containerWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, width in containerWidth = width }
                }
            }
    }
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

// MARK: - Two-page spreads (iPad)

extension Theme {
    /// Widest content on a regular-width window when a screen shows two columns.
    static let spreadWidth: CGFloat = 1120
    /// Narrowest window that gets a two-column spread (home, recipes, recipe detail).
    static let spreadMinWidth: CGFloat = 760
    /// Narrowest window for list flows split in two (planner days, shopping aisles).
    static let wideSpreadMinWidth: CGFloat = 1000
    /// Gap between the two columns of a spread.
    static let spreadGutter: CGFloat = Space.s8
}

/// Whether a screen lays its content out as two columns. Always `false` on compact width, so the
/// iPhone layout never changes.
enum SpreadLayout {
    static func isSpread(
        sizeClass: UserInterfaceSizeClass?,
        width: CGFloat,
        minimum: CGFloat = Theme.spreadMinWidth
    ) -> Bool {
        sizeClass == .regular && width >= minimum
    }

    /// Content column width for `readableContentWidth(_:)`: wide for a spread, the readable
    /// column otherwise.
    static func contentWidth(isSpread: Bool) -> CGFloat {
        isSpread ? Theme.spreadWidth : Theme.readableWidth
    }
}

extension View {
    /// Writes this view's width into `width` (screen-level measurement for `SpreadLayout`).
    /// Apply it outside `readableContentWidth(_:)` so it reads the whole window width.
    func readsWidth(_ width: Binding<CGFloat>) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width.wrappedValue = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, newWidth in width.wrappedValue = newWidth }
            }
        }
    }
}

/// Two top-aligned columns of equal width.
struct SpreadColumns<Leading: View, Trailing: View>: View {
    let spacing: CGFloat
    let leading: Leading
    let trailing: Trailing

    init(
        spacing: CGFloat = Theme.spreadGutter,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.spacing = spacing
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .top, spacing: spacing) {
            leading
                .frame(maxWidth: .infinity, alignment: .topLeading)
            trailing
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }
}
