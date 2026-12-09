import SwiftUI

/// Empty / error state for the recipe screens (docs/design/SYSTEM.md §5.14 EmptyBlock): placeholder
/// plate (1pt `ruleStrong` ring), `title1` Archivo title, `reading` message in `inkSoft`, then an
/// optional button and an optional text button. Left-aligned, never centred, no symbol.
///
/// Local to group B screens (the v1 shared `EmptyStateView` was removed).
struct RecipeEmptyBlock: View {
    struct Action {
        let title: String
        var identifier: String? = nil
        let perform: () -> Void
    }

    enum PrimaryStyle {
        /// Coral fill: only when the screen has no other primary.
        case filled
        /// Ink border.
        case outlined
    }

    let title: String
    let message: String
    var kicker: String? = nil
    var kickerColor: Color = .inkSoft
    var primary: Action? = nil
    var primaryStyle: PrimaryStyle = .outlined
    var secondary: Action? = nil
    /// Ingredients of the still life above the title (v3).
    var still: [String] = EmptyStill.recipes

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            EmptyStill(still)
            if let kicker {
                Kicker(kicker, color: kickerColor)
            }
            Text(verbatim: title)
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: message)
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
            if primary != nil || secondary != nil {
                actions
                    .padding(.top, Space.s2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Space.s8)
    }

    @ViewBuilder
    private var actions: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            if let primary {
                primaryButton(primary)
            }
            if let secondary {
                Button(secondary.title, action: secondary.perform)
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier(secondary.identifier ?? "")
            }
        }
    }

    @ViewBuilder
    private func primaryButton(_ action: Action) -> some View {
        switch primaryStyle {
        case .filled:
            Button(action.title, action: action.perform)
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier(action.identifier ?? "")
        case .outlined:
            Button(action.title, action: action.perform)
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier(action.identifier ?? "")
        }
    }
}
